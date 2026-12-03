//
//  ScanLabelRequestBuilder.swift
//  Pock
//

import Foundation

/// Builds API payloads from on-device OCR + rule drafts.
enum ScanLabelRequestBuilder {
    private static let isoDay: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    static func request(
        document: ScannedDocument,
        rules: [ScanDraft],
        context: ScanContext,
        mode: ScanLabelAPI.Mode = .improveOrBreakdown
    ) -> ScanLabelAPI.Request {
        let kind = rulesKind(rules: rules, document: document)
        let hint = documentKindHint(rulesKind: kind, document: document)
        return ScanLabelAPI.Request(
            schemaVersion: ScanLabelAPI.schemaVersion,
            locale: preferredLocale,
            currency: context.currencyCode,
            mode: mode,
            document: ScanLabelAPI.Document(
                kindHint: hint,
                transcript: document.transcript,
                money: moneyPayload(from: document),
                dates: datesPayload(from: document, context: context)
            ),
            rules: ScanLabelAPI.Rules(
                kind: kind,
                drafts: rules.map { draftPayload($0) }
            ),
            memory: ScanLabelAPI.Memory(
                merchants: context.memory.scanLabelMerchants()
            ),
            allowedCategories: SpendCategory.allCases.map(\.rawValue)
        )
    }

    static func rulesKind(rules: [ScanDraft], document: ScannedDocument) -> ScanLabelAPI.RulesKind {
        if rules.isEmpty { return .empty }
        if ReceiptFieldParser.looksLikePaymentConfirmation(document.transcript) {
            return .singlePayment
        }
        if rules.count >= 2 {
            let days = Set(rules.map { Calendar.current.startOfDay(for: $0.date) })
            if days.count >= 2 { return .statementRows }
            return .retailLineItems
        }
        return .singlePayment
    }

    static func documentKindHint(
        rulesKind: ScanLabelAPI.RulesKind,
        document: ScannedDocument
    ) -> ScanLabelAPI.DocumentKind {
        switch rulesKind {
        case .statementRows:
            return .bankStatement
        case .retailLineItems:
            return .retailReceipt
        case .empty:
            return .unknown
        case .singlePayment:
            if ReceiptFieldParser.looksLikePaymentConfirmation(document.transcript) {
                return .paymentConfirmation
            }
            return .totalOnly
        }
    }

    static func scanDrafts(
        from response: ScanLabelAPI.Response,
        fallbackDate: Date
    ) -> [ScanDraft] {
        response.drafts.compactMap { draft in
            guard let type = TransactionType(rawValue: draft.type)
                    ?? parseType(draft.type),
                  let category = SpendCategory(rawValue: draft.category)
                    ?? clampedCategory(draft.category)
            else { return nil }
            let date = ScanDateParser.date(from: draft.date) ?? fallbackDate
            return ScanDraft(
                title: draft.title,
                amount: draft.amount,
                type: type,
                category: category,
                date: date,
                note: draft.note ?? ""
            )
        }
    }

    /// Fail-closed merge: amounts (and for statements, count/date/type) stay OCR-grounded.
    static func validatedDrafts(
        cloud: [ScanDraft],
        rules: [ScanDraft],
        document: ScannedDocument,
        kind: ScanLabelAPI.RulesKind
    ) -> [ScanDraft] {
        let grounded = cloud.filter { isAmountGrounded($0.amount, in: document) }
        guard !grounded.isEmpty else { return rules }
        guard !rules.isEmpty else { return grounded }

        switch kind {
        case .statementRows:
            guard grounded.count == rules.count else { return rules }
            return zip(grounded, rules).map { cloudDraft, rule in
                mergePolish(cloud: cloudDraft, rule: rule, lockFinance: true)
            }

        case .retailLineItems:
            // Keep a full grounded basket; do not accept a collapsed single total.
            guard grounded.count >= 2 else { return rules }
            if grounded.count == rules.count {
                return zip(grounded, rules).map { cloudDraft, rule in
                    mergePolish(cloud: cloudDraft, rule: rule, lockFinance: true)
                }
            }
            return grounded.map { draft in
                var result = draft
                result.date = preferDate(result.date, rules: rules, document: document)
                return result
            }

        case .singlePayment, .empty:
            guard grounded.count == 1, rules.count <= 1,
                  var merged = grounded.first
            else { return rules.isEmpty ? grounded : rules }
            if let rule = rules.first {
                merged = mergePolish(cloud: merged, rule: rule, lockFinance: true)
            }
            return [merged]
        }
    }

    static func shouldUseCloudLabel(
        rules: [ScanDraft],
        document: ScannedDocument,
        cloud: ScanCloudAssist
    ) -> Bool {
        guard cloud.isActive else { return false }
        let kind = rulesKind(rules: rules, document: document)
        switch kind {
        case .empty:
            return true
        case .statementRows, .retailLineItems:
            return rules.contains { $0.category == .other || isWeakTitle($0.title) }
        case .singlePayment:
            guard let draft = rules.first else { return true }
            if ReceiptFieldParser.looksLikePaymentConfirmation(document.transcript) {
                return isWeakTitle(draft.title) || draft.category == .other
            }
            return draft.category == .other || isWeakTitle(draft.title)
        }
    }

    // MARK: - Private

    private static var preferredLocale: String {
        Locale.preferredLanguages.first ?? "id-ID"
    }

    private static func moneyPayload(from document: ScannedDocument) -> [ScanLabelAPI.Money] {
        document.money.map { money in
            let raw = money.leadingText.isEmpty
                ? nil
                : document.line(at: money.lineIndex)?.text
            return ScanLabelAPI.Money(value: money.value, raw: raw)
        }
    }

    private static func datesPayload(
        from document: ScannedDocument,
        context: ScanContext
    ) -> [ScanLabelAPI.DateValue] {
        var seen = Set<String>()
        var results: [ScanLabelAPI.DateValue] = []

        for row in document.rows {
            for date in ScanDateParser.dates(in: row.text, notAfter: context.now) {
                let iso = isoDay.string(from: date)
                guard seen.insert(iso).inserted else { continue }
                results.append(ScanLabelAPI.DateValue(iso: iso, raw: row.text))
            }
        }
        for date in document.detectedDates where date <= context.now {
            let iso = isoDay.string(from: date)
            guard seen.insert(iso).inserted else { continue }
            results.append(ScanLabelAPI.DateValue(iso: iso, raw: nil))
        }
        return results
    }

    private static func draftPayload(_ draft: ScanDraft) -> ScanLabelAPI.Draft {
        ScanLabelAPI.Draft(
            title: draft.title,
            amount: draft.amount,
            type: draft.type.rawValue,
            category: draft.category.rawValue,
            date: isoDay.string(from: draft.date),
            note: draft.note.isEmpty ? nil : draft.note,
            evidence: nil,
            confidence: nil
        )
    }

    private static func mergePolish(
        cloud: ScanDraft,
        rule: ScanDraft,
        lockFinance: Bool
    ) -> ScanDraft {
        var merged = cloud
        if lockFinance {
            merged.amount = rule.amount
            merged.date = rule.date
            merged.type = rule.type
        }
        if isWeakTitle(merged.title) {
            merged.title = rule.title
        }
        if merged.category == .other {
            merged.category = rule.category
        }
        if merged.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            merged.note = rule.note
        }
        return merged
    }

    private static func preferDate(
        _ date: Date,
        rules: [ScanDraft],
        document: ScannedDocument
    ) -> Date {
        if let match = rules.first(where: {
            Calendar.current.isDate($0.date, inSameDayAs: date)
        })?.date {
            return match
        }
        if document.detectedDates.contains(where: {
            Calendar.current.isDate($0, inSameDayAs: date)
        }) {
            return date
        }
        return rules.first?.date ?? date
    }

    private static func isAmountGrounded(_ amount: Double, in document: ScannedDocument) -> Bool {
        document.money.contains { abs($0.value - amount) < 0.01 }
    }

    private static func isWeakTitle(_ title: String) -> Bool {
        let key = MerchantLexicon.normalize(title)
        let weak: Set<String> = [
            "", "expense", "income", "payment", "pembayaran", "transfer", "transfer qris",
            "qris", "total", "receipt", "struk", "transaction", "transaksi",
        ]
        return weak.contains(key) || key.count < 3
    }

    private static func parseType(_ raw: String) -> TransactionType? {
        switch raw.lowercased() {
        case "expense", "debit", "out": return .expense
        case "income", "credit", "in": return .income
        default: return nil
        }
    }

    private static func clampedCategory(_ raw: String) -> SpendCategory? {
        switch raw.lowercased() {
        case "groceries", "grocery": return .shopping
        default: return nil
        }
    }
}
