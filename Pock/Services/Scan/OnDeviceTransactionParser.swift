//
//  OnDeviceTransactionParser.swift
//  Pock
//

import Foundation
import FoundationModels

enum ScanParseError: LocalizedError {
    case noTransactions

    var errorDescription: String? {
        "Couldn't find any transactions in that scan."
    }
}

enum OnDeviceTransactionParser {
    static var isAppleIntelligenceAvailable: Bool {
        guard #available(iOS 26.0, *) else { return false }
        if case .available = SystemLanguageModel.default.availability {
            return true
        }
        return false
    }

    static func drafts(
        from documents: [ScannedDocument],
        context: ScanContext,
        onProgress: ScanProgressHandler? = nil
    ) async throws -> [ScanDraft] {
        var results: [ScanDraft] = []
        for document in documents where !document.transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            try Task.checkCancellation()
            let parsed = await drafts(from: document, context: context, onProgress: onProgress)
            try Task.checkCancellation()
            results.append(contentsOf: parsed)
        }
        guard !results.isEmpty else { throw ScanParseError.noTransactions }
        return results
    }

    static func drafts(
        from text: String,
        currencyCode: String,
        memory: MerchantMemory,
        cloudAssist: ScanCloudAssist = .disabled,
        onProgress: ScanProgressHandler? = nil
    ) async throws -> [ScanDraft] {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw ScanExtractError.noText }
        let document = ScannedDocument(plainText: trimmed, currencyCode: currencyCode)
        return try await drafts(
            from: [document],
            context: ScanContext(
                currencyCode: currencyCode,
                memory: memory,
                cloudAssist: cloudAssist
            ),
            onProgress: onProgress
        )
    }

    private static func drafts(
        from document: ScannedDocument,
        context: ScanContext,
        onProgress: ScanProgressHandler? = nil
    ) async -> [ScanDraft] {
        await report(.findingTransactions, to: onProgress)
        let rules = ReceiptFieldParser.drafts(from: document, context: context)

        // Cloud assist is paused (Settings toggle hidden). Prefer Apple Intelligence
        // for every single-draft scan when the on-device model is available.
        if #available(iOS 26.0, *), isAppleIntelligenceAvailable,
           shouldUseAppleIntelligence(rules: rules, document: document) {
            await report(.appleIntelligence, to: onProgress)
            if let extracted = try? await draftsWithAppleIntelligence(
                document: document,
                context: context
            ), !extracted.isEmpty {
                let validated = ruleValidatedDrafts(
                    appleIntelligence: extracted,
                    rules: rules,
                    document: document
                )
                if !validated.isEmpty {
                    return finish(validated, engine: nil, context: context, body: document.transcript)
                }
            }
        }

        return finish(rules, engine: .onDevice, context: context, body: document.transcript)
    }

    /// Polishes drafts and stamps `labelEngine` when `engine` is set.
    /// Pass `nil` to keep engines already set by `ruleValidatedDrafts` (AI vs rules fallback).
    private static func finish(
        _ drafts: [ScanDraft],
        engine: ScanLabelEngine?,
        context: ScanContext,
        body: String
    ) -> [ScanDraft] {
        drafts.map { draft in
            var polished = polish(draft, context: context, body: body)
            if let engine {
                polished.labelEngine = engine
            }
            return polished
        }
    }

    private static func draftsWithCloudLabel(
        document: ScannedDocument,
        rules: [ScanDraft],
        context: ScanContext
    ) async -> [ScanDraft]? {
        let kind = ScanLabelRequestBuilder.rulesKind(rules: rules, document: document)
        let request = ScanLabelRequestBuilder.request(
            document: document,
            rules: rules,
            context: context
        )
        do {
            let response = try await ScanLabelAPIClient().label(request)
            if response.strategy == .rulesFallback {
                return nil
            }
            let cloud = ScanLabelRequestBuilder.scanDrafts(
                from: response,
                fallbackDate: context.now
            )
            let validated = ScanLabelRequestBuilder.validatedDrafts(
                cloud: cloud,
                rules: rules,
                document: document,
                kind: kind
            )
            return validated.isEmpty ? nil : validated
        } catch {
            // Network / rate limit / misconfig → stay on-device silently.
            return nil
        }
    }

    private static func report(_ stage: ScanProcessingStage, to onProgress: ScanProgressHandler?) async {
        guard let onProgress else { return }
        await MainActor.run {
            onProgress(stage)
        }
    }

    @available(iOS 26.0, *)
    private static func draftsWithAppleIntelligence(
        document: ScannedDocument,
        context: ScanContext
    ) async throws -> [ScanDraft] {
        let categories = SpendCategory.allCases.map(\.rawValue).joined(separator: ", ")
        let today = dateFormatter.string(from: context.now)
        let session = LanguageModelSession(
            instructions: """
            Extract one ambiguous spending transaction from OCR text.
            Amounts are \(context.currencyCode): use only an exact value in the OCR text, never estimate.
            Ignore account numbers, IDs, dates, times, tax, change, and headers.
            type is expense or income; category is one of: \(categories).
            Use YYYY-MM-DD, defaulting to \(today). Title is the merchant or payee.
            """
        )

        let prompt = """
        Return one transaction from this OCR text:

        \(document.transcript)
        """

        let response = try await session.respond(
            to: prompt,
            generating: [ExtractedTransaction].self,
            options: GenerationOptions(maximumResponseTokens: 96)
        )

        return response.content.compactMap { draft(from: $0, fallbackDate: context.now) }
    }

    /// Prefer Apple Intelligence for every single-draft scan while cloud assist is paused.
    /// Multi-row statements and retail line-item baskets stay rules-only so the model cannot
    /// collapse, drop, or invent rows.
    static func shouldUseAppleIntelligence(
        rules: [ScanDraft],
        document: ScannedDocument
    ) -> Bool {
        _ = document
        return rules.count <= 1
    }

    /// Prevents an ungrounded model result from becoming financial data. Rules establish
    /// amounts, dates, types, and the number of statement rows; AI may still supply a useful
    /// title, category, or note for ambiguous receipts.
    static func ruleValidatedDrafts(
        appleIntelligence: [ScanDraft],
        rules: [ScanDraft],
        document: ScannedDocument
    ) -> [ScanDraft] {
        let grounded = appleIntelligence.filter { isAmountGrounded($0.amount, in: document) }
        guard !grounded.isEmpty else { return rules }
        guard !rules.isEmpty else {
            return grounded.map { draft in
                var tagged = draft
                tagged.labelEngine = .appleIntelligence
                return tagged
            }
        }

        // Statement rows and retail line items stay tied to the OCR layout. Do not let a
        // model merge, drop, or invent rows.
        guard grounded.count == 1, rules.count == 1,
              var merged = grounded.first, let rule = rules.first
        else {
            return rules
        }

        // Prefer the model's description when it is meaningful, but anchor financial fields
        // to OCR-backed rules. This avoids mistaking taxes, change, or an ID for the payment.
        merged.amount = rule.amount
        merged.date = rule.date
        merged.type = rule.type
        if isWeakTitle(merged.title) {
            merged.title = rule.title
        }
        if merged.category == .other {
            merged.category = rule.category
        }
        merged.labelEngine = .appleIntelligence
        return [merged]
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

    private static func polish(_ draft: ScanDraft, context: ScanContext, body: String) -> ScanDraft {
        var result = draft
        if let canonical = context.memory.canonicalTitle(for: result.title) {
            result.title = canonical
        }
        if let learned = context.memory.category(for: result.title, type: result.type) {
            result.category = learned
        } else if let known = MerchantLexicon.category(for: result.title, type: result.type) {
            result.category = known
        } else if result.category == .other {
            result.category = guessCategory(
                from: result.title,
                type: result.type,
                body: body,
                memory: context.memory
            )
        }
        return result
    }

    @available(iOS 26.0, *)
    private static func draft(from item: ExtractedTransaction, fallbackDate: Date) -> ScanDraft? {
        let title = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let amount = abs(item.amount)
        guard amount > 0 else { return nil }
        let type = parseType(item.type) ?? .expense
        let category = parseCategory(item.category, type: type)
        return ScanDraft(
            title: title.isEmpty ? category.title : title,
            amount: amount,
            type: type,
            category: category,
            date: parseDate(item.date) ?? fallbackDate,
            note: item.note.trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }

    static func parseType(_ raw: String?) -> TransactionType? {
        guard let raw else { return nil }
        switch raw.lowercased() {
        case "expense", "debit", "out", "spend", "spending", "bill", "bills", "invoice":
            return .expense
        case "income", "credit", "in":
            return .income
        default:
            return TransactionType(rawValue: raw.lowercased())
        }
    }

    static func parseCategory(_ raw: String?, type: TransactionType) -> SpendCategory {
        guard let raw, !raw.isEmpty else {
            switch type {
            case .income: return .salary
            case .expense: return .other
            }
        }
        let key = raw.lowercased()
        if let match = SpendCategory(rawValue: key) {
            return match
        }
        if let match = SpendCategory.allCases.first(where: { $0.title.lowercased() == key }) {
            return match
        }
        return guessCategory(from: key, type: type)
    }

    static func guessCategory(
        from title: String,
        type: TransactionType,
        body: String = "",
        memory: MerchantMemory? = nil
    ) -> SpendCategory {
        if let memory, let learned = memory.category(for: title, type: type) {
            return learned
        }
        if let known = MerchantLexicon.category(for: title, type: type) {
            return known
        }
        if !body.isEmpty, let fromBody = MerchantLexicon.category(for: body, type: type) {
            return fromBody
        }

        let key = title.lowercased()
        if type == .income { return guessIncomeCategory(from: key) }
        // Substring fallbacks catch OCR that glues words together, which the lexicon misses.
        if key.contains("coffee") || key.contains("kopi") || key.contains("starbucks") { return .coffee }
        if key.contains("grab") || key.contains("gojek") || key.contains("uber") || key.contains("taxi") || key.contains("tol") {
            return .transport
        }
        if key.contains("rs ") || key.contains("hospital") || key.contains("apotek") || key.contains("pharmacy") {
            return .health
        }
        if key.contains("pln") || key.contains("pdam") || key.contains("internet") || key.contains("wifi") || key.contains("bill") {
            return .bills
        }
        if key.contains("netflix") || key.contains("spotify") || key.contains("cinema") || key.contains("bioskop") {
            return .entertainment
        }
        if key.contains("indomaret") || key.contains("alfamart") || key.contains("alfamidi")
            || key.contains("fami") || key.contains("family mart") || key.contains("minimarket")
            || key.contains("mall") || key.contains("uniqlo") {
            return .shopping
        }
        if key.contains("makan") || key.contains("resto") || key.contains("restaurant") || key.contains("warung") || key.contains("mcdonald") {
            return .food
        }
        switch type {
        case .income: return .salary
        case .expense: return .other
        }
    }

    private static func guessIncomeCategory(from key: String) -> SpendCategory {
        if key.contains("freelance") || key.contains("gig") || key.contains("project")
            || key.contains("klien") || key.contains("client") || key.contains("upwork")
            || key.contains("fiverr") || key.contains("contract") {
            return .freelance
        }
        if key.contains("bonus") || key.contains("thr") || key.contains("insentif")
            || key.contains("incentive") || key.contains("commission") || key.contains("komisi")
            || key.contains("lembur") || key.contains("overtime") {
            return .bonus
        }
        if key.contains("invest") || key.contains("dividend") || key.contains("dividen")
            || key.contains("bunga") || key.contains("interest") || key.contains("saham")
            || key.contains("crypto") || key.contains("yield") {
            return .investment
        }
        if key.contains("gift") || key.contains("hadiah") || key.contains("angpao")
            || key.contains("orang tua") || key.contains("parents") {
            return .gift
        }
        return .salary
    }

    static func parseDate(_ raw: String?) -> Date? {
        guard let raw, !raw.isEmpty else { return nil }
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let date = dateFormatter.date(from: value) { return date }
        if let date = dateTimeFormatter.date(from: value) { return date }
        for formatter in flexibleDateFormatters {
            let prefix = String(value.prefix(10))
            if let date = formatter.date(from: prefix) { return date }
            if let date = formatter.date(from: value) { return date }
        }
        return nil
    }

    static func parseAmount(_ raw: String) -> Double? {
        var cleaned = raw
            .replacingOccurrences(of: "Rp", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: "$", with: "")
            .replacingOccurrences(of: " ", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        if cleaned.contains(",") && cleaned.contains(".") {
            if let lastComma = cleaned.lastIndex(of: ","), let lastDot = cleaned.lastIndex(of: ".") {
                if lastComma > lastDot {
                    cleaned = cleaned.replacingOccurrences(of: ".", with: "")
                    cleaned = cleaned.replacingOccurrences(of: ",", with: ".")
                } else {
                    cleaned = cleaned.replacingOccurrences(of: ",", with: "")
                }
            }
        } else if cleaned.contains(",") {
            let parts = cleaned.split(separator: ",")
            if parts.count == 2, parts[1].count <= 2 {
                cleaned = cleaned.replacingOccurrences(of: ",", with: ".")
            } else {
                cleaned = cleaned.replacingOccurrences(of: ",", with: "")
            }
        } else if cleaned.contains(".") {
            let parts = cleaned.split(separator: ".")
            if parts.count > 1, parts.last?.count == 3 {
                cleaned = cleaned.replacingOccurrences(of: ".", with: "")
            }
        }

        return Double(cleaned).map(abs)
    }

    static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    private static let dateTimeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter
    }()

    static let flexibleDateFormatters: [DateFormatter] = {
        ["dd/MM/yyyy", "d/M/yyyy", "dd-MM-yyyy", "d-M-yyyy", "dd/MM/yyyy HH:mm:ss"].map { format in
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = .current
            formatter.dateFormat = format
            return formatter
        }
    }()
}

@available(iOS 26.0, *)
@Generable
struct ExtractedTransaction {
    @Guide(description: "Merchant or short description")
    var title: String

    @Guide(description: "Positive amount with no currency symbol")
    var amount: Double

    @Guide(description: "expense or income")
    var type: String

    @Guide(description: "One of food, coffee, transport, shopping, bills, entertainment, health, salary, freelance, bonus, investment, gift, other")
    var category: String

    @Guide(description: "Date as YYYY-MM-DD")
    var date: String

    var note: String
}

enum ReceiptHeuristicParser {
    static func confirmationDraft(from text: String) -> ScanDraft? {
        guard looksLikePaymentConfirmation(text) else { return nil }
        let lines = coalesceCurrencyLines(normalizedLines(text))
        guard let paid = bestAmount(in: text, lines: lines) else { return nil }

        let title = confirmationTitle(in: lines, amount: paid, fullText: text) ?? "Transfer QRIS"
        return ScanDraft(
            title: title,
            amount: paid.value,
            type: .expense,
            category: OnDeviceTransactionParser.guessCategory(from: title, type: .expense),
            date: confirmationDate(in: text) ?? .now,
            note: confirmationNote(in: lines)
        )
    }

    static func drafts(from text: String) -> [ScanDraft] {
        if let confirmation = confirmationDraft(from: text) {
            return [confirmation]
        }

        let lines = coalesceCurrencyLines(normalizedLines(text))
        var rows: [(title: String, amount: Double)] = []
        for line in lines where !isMetadataLine(line) {
            let amounts = moneyAmounts(in: line, requireCurrency: false)
            guard let amount = amounts.last else { continue }
            let title = stripMoney(from: line)
            if shouldSkipItem(title) || shouldSkipItem(line) { continue }
            rows.append((title.isEmpty ? "Expense" : title, amount.value))
        }

        if rows.count >= 3, looksLikeItemizedList(text) {
            return rows.map { row in
                ScanDraft(
                    title: row.title,
                    amount: row.amount,
                    type: .expense,
                    category: OnDeviceTransactionParser.guessCategory(from: row.title, type: .expense),
                    date: confirmationDate(in: text) ?? .now
                )
            }
        }

        guard let largest = rows.max(by: { $0.amount < $1.amount }) else { return [] }
        let merchant = lines.first {
            moneyAmounts(in: $0, requireCurrency: false).isEmpty
                && $0.count > 2
                && !isMetadataLine($0)
                && !shouldSkipItem($0)
                && looksLikePersonOrMerchant($0)
        } ?? largest.title

        return [
            ScanDraft(
                title: merchant,
                amount: largest.amount,
                type: .expense,
                category: OnDeviceTransactionParser.guessCategory(from: merchant, type: .expense),
                date: confirmationDate(in: text) ?? .now
            )
        ]
    }

    static func sanitize(_ drafts: [ScanDraft], ocr: String) -> [ScanDraft] {
        if let confirmation = confirmationDraft(from: ocr) {
            return [confirmation]
        }

        let plausible = drafts.filter { isPlausibleMoney($0.amount) }
        guard looksLikePaymentConfirmation(ocr) else {
            return plausible.isEmpty ? drafts : plausible
        }
        if let paid = bestAmount(in: ocr, lines: coalesceCurrencyLines(normalizedLines(ocr))),
           let match = plausible.min(by: { abs($0.amount - paid.value) < abs($1.amount - paid.value) }) {
            return [match]
        }
        if let first = plausible.first {
            return [first]
        }
        return drafts
    }

    private struct MoneyHit {
        var value: Double
        var labeled: Bool
        var location: Int
    }

    private static let moneyPattern =
        #"(?i)(rp\.?\s*|idr\s*)?(\d{1,3}(?:[., ]\d{3})+(?:[.,]\d{2})?|\d{1,7}[.,]\d{2})"#
    private static let labeledIntegerPattern = #"(?i)(?:rp\.?\s*|idr\s*)(\d{4,9})(?!\d)"#

    private static func bestAmount(in text: String, lines: [String]) -> MoneyHit? {
        let hits = uniqueAmounts(
            moneyAmounts(in: text, requireCurrency: true)
                + lines.flatMap { moneyAmounts(in: $0, requireCurrency: false) }
        ).filter { hit in
            hit.labeled || !isAmountInIdentifierContext(text, location: hit.location)
        }

        let labeled = hits.filter(\.labeled)
        if labeled.count == 1 { return labeled[0] }
        if labeled.count > 1 {
            return amountNearSuccessMarker(in: text, from: labeled) ?? labeled.min(by: { $0.value < $1.value })
        }
        return hits.max(by: { $0.value < $1.value })
    }

    private static func amountNearSuccessMarker(in text: String, from hits: [MoneyHit]) -> MoneyHit? {
        let key = text.lowercased()
        let markers = ["berhasil", "success", "paid", "total"]
        guard let marker = markers.compactMap({ key.range(of: $0)?.lowerBound }).min() else {
            return nil
        }
        let markerUTF16 = marker.utf16Offset(in: key)
        return hits.min(by: { abs($0.location - markerUTF16) < abs($1.location - markerUTF16) })
    }

    private static func moneyAmounts(in text: String, requireCurrency: Bool) -> [MoneyHit] {
        guard let regex = try? NSRegularExpression(pattern: moneyPattern) else { return [] }
        let range = NSRange(text.startIndex..., in: text)
        var hits: [MoneyHit] = []

        for match in regex.matches(in: text, range: range) {
            let labeled = match.range(at: 1).location != NSNotFound
            if requireCurrency && !labeled { continue }
            guard let amountRange = Range(match.range(at: 2), in: text),
                  let value = OnDeviceTransactionParser.parseAmount(String(text[amountRange])),
                  isPlausibleMoney(value)
            else { continue }
            hits.append(MoneyHit(value: value, labeled: labeled, location: match.range.location))
        }

        if let labeledRegex = try? NSRegularExpression(pattern: labeledIntegerPattern) {
            for match in labeledRegex.matches(in: text, range: range) {
                guard let amountRange = Range(match.range(at: 1), in: text),
                      let value = OnDeviceTransactionParser.parseAmount(String(text[amountRange])),
                      isPlausibleMoney(value)
                else { continue }
                hits.append(MoneyHit(value: value, labeled: true, location: match.range.location))
            }
        }

        return uniqueAmounts(hits)
    }

    private static func uniqueAmounts(_ hits: [MoneyHit]) -> [MoneyHit] {
        var seen: Set<Int> = []
        return hits.filter { hit in
            let key = Int(hit.value) ^ hit.location
            return seen.insert(key).inserted
        }
    }

    private static func isPlausibleMoney(_ value: Double) -> Bool {
        value >= 100 && value < 1_000_000_000
    }

    private static func isAmountInIdentifierContext(_ text: String, location: Int) -> Bool {
        let prefixLocation = max(0, location - 28)
        let length = location - prefixLocation
        guard length > 0,
              let start = Range(NSRange(location: prefixLocation, length: length), in: text) else {
            return false
        }
        let prefix = text[start].lowercased()
        let tokens = ["pan", "rekening", "no. transaksi", "no transaksi", "transaction id", "account"]
        return tokens.contains { prefix.contains($0) }
    }

    private static func looksLikePaymentConfirmation(_ text: String) -> Bool {
        let key = text.lowercased()
        let tokens = [
            "qris", "berhasil", "beneficiary", "no. transaksi", "no transaksi",
            "transaction id", "bukti transfer", "bukti pembayaran", "payment success",
            "e-wallet", "gopay", "ovo", "shopeepay",
        ]
        if tokens.contains(where: { key.contains($0) }) { return true }
        return key.contains("tujuan") && key.contains("rp")
    }

    private static func looksLikeItemizedList(_ text: String) -> Bool {
        let key = text.lowercased()
        return key.contains("qty") || key.contains("item") || key.contains("subtotal")
            || key.contains("sku") || key.contains("dine") || key.contains("take away")
    }

    private static func normalizedLines(_ text: String) -> [String] {
        text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private static func coalesceCurrencyLines(_ lines: [String]) -> [String] {
        var result: [String] = []
        var index = 0
        while index < lines.count {
            let line = lines[index]
            if line.range(of: #"^(?i)rp\.?$"#, options: .regularExpression) != nil,
               index + 1 < lines.count {
                result.append(line + " " + lines[index + 1])
                index += 2
                continue
            }
            result.append(line)
            index += 1
        }
        return result
    }

    private static func confirmationTitle(in lines: [String], amount: MoneyHit, fullText: String) -> String? {
        if let amountLine = lines.first(where: { moneyAmounts(in: $0, requireCurrency: false).contains { $0.value == amount.value } }),
           let index = lines.firstIndex(of: amountLine) {
            let next = lines.dropFirst(index + 1).prefix(4).first {
                looksLikePersonOrMerchant($0) && !isMetadataLine($0) && !isIgnoredMerchant($0)
            }
            if let next { return tidyTitle(next) }
        }

        if let tujuanIndex = lines.firstIndex(where: { $0.lowercased().contains("tujuan") }) {
            let name = lines.dropFirst(tujuanIndex + 1).prefix(3).first {
                looksLikePersonOrMerchant($0) && !isMetadataLine($0)
            }
            if let name { return tidyTitle(name) }
        }

        if let afterAmount = merchantAfterAmount(in: fullText, amount: amount) {
            return afterAmount
        }

        if let transfer = lines.first(where: {
            let key = $0.lowercased()
            return key.contains("qris") || key.contains("transfer")
        }) {
            return tidyTitle(transfer)
        }
        return nil
    }

    private static func merchantAfterAmount(in text: String, amount: MoneyHit) -> String? {
        guard amount.location >= 0, amount.location <= text.utf16.count else { return nil }
        let start = String.Index(utf16Offset: amount.location, in: text)
        let pieces = text[start...]
            .split(omittingEmptySubsequences: true, whereSeparator: { $0.isNewline || $0.isWhitespace })
            .map(String.init)
            .dropFirst()
            .prefix(8)
        return pieces.map(tidyTitle).first {
            looksLikePersonOrMerchant($0) && !isMetadataLine($0) && !isIgnoredMerchant($0)
        }
    }

    private static func confirmationDate(in text: String) -> Date? {
        let pattern = #"\b(\d{1,2}[/-]\d{1,2}[/-]\d{2,4})"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        if let match = regex.firstMatch(in: text, range: range),
           let dateRange = Range(match.range(at: 1), in: text) {
            return OnDeviceTransactionParser.parseDate(String(text[dateRange]))
        }
        return nil
    }

    private static func confirmationNote(in lines: [String]) -> String {
        if let tujuanIndex = lines.firstIndex(where: { $0.lowercased().contains("tujuan") }) {
            let name = lines.dropFirst(tujuanIndex + 1).prefix(3).first {
                looksLikePersonOrMerchant($0) && !isMetadataLine($0)
            }
            if let name { return tidyTitle(name) }
        }
        return ""
    }

    private static func looksLikePersonOrMerchant(_ line: String) -> Bool {
        let compact = line.replacingOccurrences(of: " ", with: "")
        guard compact.count >= 2, compact.count <= 48 else { return false }
        if line.filter(\.isLetter).count < 2 { return false }
        if moneyAmounts(in: line, requireCurrency: false).isEmpty == false { return false }
        return true
    }

    private static func isIgnoredMerchant(_ line: String) -> Bool {
        let tokens: Set<String> = [
            "qr", "ok", "bca", "bri", "bni", "qris", "pan", "idr", "rp", "berhasil",
            "success", "transfer", "tujuan", "dari",
        ]
        return tokens.contains(line.lowercased())
    }

    private static func tidyTitle(_ line: String) -> String {
        line.replacingOccurrences(
            of: #"^(tujuan|kepada|to|merchant|nama)\s*:?\s*"#,
            with: "",
            options: [.regularExpression, .caseInsensitive]
        )
        .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func isMetadataLine(_ line: String) -> Bool {
        let key = line.lowercased()
        let tokens = [
            "beneficiary", "pan", "rekening", "no. transaksi", "no transaksi", "transaction",
            "dari:", "from:", "account", "card no", "berhasil", "success",
            "bca -", "bri -", "mandiri -", "bni -",
        ]
        if tokens.contains(where: { key.contains($0) }) { return true }
        let digits = line.filter(\.isNumber)
        if digits.count >= 10, !key.contains("rp") { return true }
        if key == "qr" || key == "ok" { return true }
        return false
    }

    private static func shouldSkipItem(_ line: String) -> Bool {
        let key = line.lowercased()
        let tokens = [
            "total", "subtotal", "sub total", "change", "kembalian", "pajak", "tax", "ppn",
            "cash", "card", "visa", "mastercard", "debit", "qty", "jumlah", "grand total",
        ]
        return tokens.contains { key == $0 || key.hasPrefix($0) } || isMetadataLine(line)
    }

    private static func stripMoney(from line: String) -> String {
        line.replacingOccurrences(of: moneyPattern, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
