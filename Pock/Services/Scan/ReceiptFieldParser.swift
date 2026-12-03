//
//  ReceiptFieldParser.swift
//  Pock
//

import CoreGraphics
import Foundation

struct ScanContext {
    var currencyCode: String
    var memory: MerchantMemory = MerchantMemory()
    var now: Date = .now
    /// Plus + user toggle; empty/`disabled` keeps labeling fully on-device.
    var cloudAssist: ScanCloudAssist = .disabled
}

/// The three fields a scan has to fill. Layout, merchant memory, and Apple Intelligence
/// all write into this shape so the review screen always sees the same thing.
struct ClassifiedReceipt: Equatable {
    var title: String
    var amount: Double?
    var type: TransactionType
    var category: SpendCategory
    var date: Date?

    func promptSummary(currencyCode: String) -> String {
        var lines = ["Classified fields from on-device OCR:"]
        lines.append("- title: \(title)")
        if let amount {
            let shown = amount == amount.rounded() ? String(Int(amount.rounded())) : String(amount)
            lines.append("- amount: \(shown) \(currencyCode)")
        } else {
            lines.append("- amount: unknown")
        }
        lines.append("- type: \(type.rawValue)")
        lines.append("- category: \(category.rawValue)")
        if let date {
            lines.append("- date: \(ScanDateParser.isoFormatter.string(from: date))")
        }
        return lines.joined(separator: "\n")
    }
}

/// Turns a scanned page into drafts by scoring every amount and every candidate
/// title, rather than trusting the largest number on the page.
enum ReceiptFieldParser {
    static func drafts(from document: ScannedDocument, context: ScanContext) -> [ScanDraft] {
        // Two or more independently dated money rows are a statement even if its
        // heading is missing or the rows contain QRIS and wallet names.
        let statement = statementDrafts(from: document, context: context)
        if statement.count >= 2 { return statement }

        // A confirmation with only one dated amount is still one payment.
        if looksLikePaymentConfirmation(document.transcript) {
            if let single = singleDraft(from: document, context: context) { return [single] }
            return []
        }

        // Retail baskets become one draft per priced SKU when the items look consistent.
        let items = lineItemDrafts(from: document, context: context)
        if items.count >= 2 { return items }

        if let single = singleDraft(from: document, context: context) { return [single] }
        return []
    }

    static func classify(_ document: ScannedDocument, context: ScanContext) -> ClassifiedReceipt {
        let type = transactionType(in: document)
        let amount = bestAmount(in: document, context: context)?.value
        let title = bestTitle(in: document, context: context)
        let resolvedTitle = context.memory.canonicalTitle(for: title) ?? title
        return ClassifiedReceipt(
            title: resolvedTitle,
            amount: amount,
            type: type,
            category: category(
                title: resolvedTitle,
                body: document.transcript,
                type: type,
                memory: context.memory
            ),
            date: bestDate(in: document, context: context)
        )
    }

    static func looksLikePaymentConfirmation(_ text: String) -> Bool {
        let key = MerchantLexicon.normalize(text)
        let tokens = [
            "qris", "berhasil", "beneficiary", "no transaksi", "transaction id",
            "bukti transfer", "bukti pembayaran", "payment success", "e wallet",
            "gopay", "ovo", "shopeepay", "linkaja",
        ]
        if tokens.contains(where: { key.contains($0) }) { return true }
        return key.contains("tujuan") && (key.contains("rp") || key.contains("idr"))
    }

    static func category(
        title: String,
        body: String,
        type: TransactionType,
        memory: MerchantMemory
    ) -> SpendCategory {
        OnDeviceTransactionParser.guessCategory(from: title, type: type, body: body, memory: memory)
    }

    // MARK: - Single transaction

    private static func singleDraft(from document: ScannedDocument, context: ScanContext) -> ScanDraft? {
        let fields = classify(document, context: context)
        guard let amount = fields.amount else { return nil }
        return ScanDraft(
            title: fields.title,
            amount: amount,
            type: fields.type,
            category: fields.category,
            date: fields.date ?? context.now
        )
    }

    // MARK: - Line items

    private struct LineItemCandidate: Equatable {
        var title: String
        var amount: Double
        var lineIndex: Int
    }

    /// Priced SKU rows on a retail receipt, excluding totals / tax / change.
    private static func lineItemDrafts(from document: ScannedDocument, context: ScanContext) -> [ScanDraft] {
        let candidates = lineItemCandidates(in: document)
        guard candidates.count >= 2,
              lineItemsAreConsistent(candidates, in: document) else { return [] }

        let fields = classify(document, context: context)
        let date = fields.date ?? context.now
        let type = fields.type
        let merchant = fields.title
        let note = isUsefulMerchantNote(merchant, items: candidates) ? merchant : ""

        return candidates.map { item in
            let title = context.memory.canonicalTitle(for: item.title) ?? item.title
            return ScanDraft(
                title: title,
                amount: item.amount,
                type: type,
                category: category(
                    title: title,
                    body: document.transcript,
                    type: type,
                    memory: context.memory
                ),
                date: date,
                note: note
            )
        }
    }

    private static func lineItemCandidates(in document: ScannedDocument) -> [LineItemCandidate] {
        let rows = document.rows
        let moneyByLine = Dictionary(grouping: document.money, by: \.lineIndex)
        var items: [LineItemCandidate] = []

        for (rowIndex, row) in rows.enumerated() {
            let rowMoney = row.lines.flatMap { moneyByLine[$0.index] ?? [] }
            guard let price = rowMoney.max(by: { $0.frame.minX < $1.frame.minX }) else { continue }

            let rawLabel = label(for: price, rows: rows, rowIndex: rowIndex)
            let normalized = MerchantLexicon.normalize(rawLabel)
            guard !isExcludedLineItemLabel(normalized) else { continue }

            let title = tidyLineItemTitle(rawLabel)
            let titleKey = MerchantLexicon.normalize(title)
            guard titleKey.count >= 2, title.filter(\.isLetter).count >= 2 else { continue }
            guard !Keywords.noise.contains(titleKey) else { continue }
            guard !looksLikeStaffOrMerchantMeta(titleKey) else { continue }

            // Require a product-like row: letters plus a trailing price, or clear leading text.
            let rowText = row.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard looksLikePricedLineItem(rowText) || !price.leadingText.isEmpty else { continue }

            items.append(
                LineItemCandidate(title: title, amount: price.value, lineIndex: price.lineIndex)
            )
        }
        return items
    }

    private static func isExcludedLineItemLabel(_ normalized: String) -> Bool {
        contains(normalized, Keywords.grandTotal)
            || contains(normalized, Keywords.total)
            || contains(normalized, Keywords.subtotal)
            || contains(normalized, Keywords.charges)
            || contains(normalized, Keywords.discount)
            || contains(normalized, Keywords.change)
            || contains(normalized, Keywords.balance)
            || contains(normalized, Keywords.quantity)
            || contains(normalized, Keywords.identifier)
    }

    /// Accept a basket when item sums match the printed total / subtotal, allowing tax.
    private static func lineItemsAreConsistent(
        _ items: [LineItemCandidate],
        in document: ScannedDocument
    ) -> Bool {
        let sum = items.reduce(0.0) { $0 + $1.amount }
        guard sum > 0 else { return false }

        let rows = document.rows
        let rowByLine = Dictionary(uniqueKeysWithValues: rows.enumerated().flatMap { rowIndex, row in
            row.lines.map { ($0.index, rowIndex) }
        })
        let itemLines = Set(items.map(\.lineIndex))

        var grandTotal: Double?
        var subtotal: Double?
        var charges = 0.0
        var discounts = 0.0

        var plainTotal: Double?
        for money in document.money where !itemLines.contains(money.lineIndex) {
            let normalized = MerchantLexicon.normalize(
                label(for: money, rows: rows, rowIndex: rowByLine[money.lineIndex])
            )
            if contains(normalized, Keywords.grandTotal) {
                grandTotal = max(grandTotal ?? 0, money.value)
            } else if contains(normalized, Keywords.subtotal) {
                subtotal = max(subtotal ?? 0, money.value)
            } else if contains(normalized, Keywords.total) {
                plainTotal = max(plainTotal ?? 0, money.value)
            }
            if contains(normalized, Keywords.charges) { charges += money.value }
            if contains(normalized, Keywords.discount) { discounts += money.value }
        }
        if grandTotal == nil { grandTotal = plainTotal }

        let tolerance = max(1.0, sum * 0.02)
        if let subtotal, abs(sum - subtotal) <= tolerance { return true }
        if let total = grandTotal {
            if abs(sum - total) <= tolerance { return true }
            if abs(sum + charges - discounts - total) <= tolerance { return true }
        }
        // No printed total: still trust a clear multi-item basket.
        return grandTotal == nil && subtotal == nil
    }

    private static func tidyLineItemTitle(_ text: String) -> String {
        text
            .replacingOccurrences(
                of: #"(?i)\b(rp|idr|usd|eur|gbp)\b\.?"#,
                with: " ",
                options: .regularExpression
            )
            .replacingOccurrences(
                of: #"[\d]{1,3}([.,]\d{3})+([.,]\d{2})?$|[\d]+[.,]\d{2}$"#,
                with: "",
                options: .regularExpression
            )
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "-:·•")))
    }

    private static func isUsefulMerchantNote(_ merchant: String, items: [LineItemCandidate]) -> Bool {
        let key = MerchantLexicon.normalize(merchant)
        guard key.count >= 3, !Keywords.noise.contains(key) else { return false }
        guard merchant != "Expense" else { return false }
        let itemKeys = Set(items.map { MerchantLexicon.normalize($0.title) })
        return !itemKeys.contains(key)
    }

    // MARK: - Amount

    static func bestAmount(in document: ScannedDocument, context: ScanContext) -> ScannedMoney? {
        let rows = document.rows
        let rowByLine = Dictionary(uniqueKeysWithValues: rows.enumerated().flatMap { rowIndex, row in
            row.lines.map { ($0.index, rowIndex) }
        })
        let medianHeight = document.medianLineHeight
        let scored = document.money.map { money in
            (money: money, score: amountScore(
                money, in: document, rows: rows, rowIndex: rowByLine[money.lineIndex],
                medianHeight: medianHeight
            ))
        }
        guard let top = scored.max(by: { $0.score < $1.score }), top.score >= 0 else { return nil }
        // Near ties usually mean no label told us which line is the total, and on a
        // receipt the total is the largest of them.
        return scored
            .filter { $0.score >= top.score - 0.5 }
            .max { $0.money.value < $1.money.value }?
            .money
    }

    private static func amountScore(
        _ money: ScannedMoney,
        in document: ScannedDocument,
        rows: [ScannedRow],
        rowIndex: Int?,
        medianHeight: CGFloat
    ) -> Double {
        var score = 0.0
        if money.isCurrencyLabeled { score += 1.5 }
        if money.isDetectorBacked { score += 0.5 }

        let label = MerchantLexicon.normalize(label(for: money, rows: rows, rowIndex: rowIndex))
        if contains(label, Keywords.grandTotal) {
            score += 6
        } else if contains(label, Keywords.total) {
            score += 3.5
        }
        if contains(label, Keywords.subtotal) { score -= 3 }
        if contains(label, Keywords.charges) { score -= 5 }
        if contains(label, Keywords.discount) { score -= 5 }
        if contains(label, Keywords.change) { score -= 5 }
        if contains(label, Keywords.balance) { score -= 4 }
        if contains(label, Keywords.quantity) { score -= 2.5 }
        if contains(label, Keywords.identifier) { score -= 8 }
        if contains(label, Keywords.success) { score += 2.5 }

        if document.hasLayout {
            let median = medianHeight
            if median > 0 {
                // Payment confirmation screens set the amount in large type.
                let ratio = money.frame.height / median
                if ratio > 1.25 { score += min((ratio - 1) * 3, 3) }
            }
            // Receipts print the total below the items.
            if money.frame.midY > 0.6 { score += 0.75 }
        }

        if money.value >= 1_000_000_000, !money.isCurrencyLabeled { score -= 5 }
        return score
    }

    /// The wording that introduces an amount: text ahead of it, then its neighbours
    /// to the left, then the line above for stacked layouts.
    private static func label(for money: ScannedMoney, rows: [ScannedRow], rowIndex: Int?) -> String {
        var parts: [String] = []
        if !money.leadingText.isEmpty { parts.append(money.leadingText) }

        if let rowIndex {
            let left = rows[rowIndex].lines
                .filter { $0.index != money.lineIndex && $0.frame.minX < money.frame.minX }
                .map(\.text)
            parts += left
            if parts.isEmpty, rowIndex > 0 {
                parts.append(rows[rowIndex - 1].text)
            }
        }
        return parts.joined(separator: " ")
    }

    // MARK: - Title

    private static func bestTitle(
        in document: ScannedDocument,
        context: ScanContext
    ) -> String {
        // Payee labels are reliable on transfer/QRIS screens; on retail receipts
        // "Nama Kasir" / "Merchant ID" must not short-circuit the store header.
        if looksLikePaymentConfirmation(document.transcript),
           let recipient = recipient(in: document) {
            return recipient
        }

        let moneyLines = Set(document.money.map(\.lineIndex))
        let medianHeight = document.medianLineHeight
        let scored = document.lines
            .map { line in
                (line: line, score: titleScore(line, in: document, moneyLines: moneyLines, medianHeight: medianHeight, context: context))
            }
            .filter { $0.score > 0 }

        if let best = scored.max(by: { $0.score < $1.score }) {
            return tidy(best.line.text)
        }
        return fallbackTitle(in: document)
    }

    private static func titleScore(
        _ line: ScannedLine,
        in document: ScannedDocument,
        moneyLines: Set<Int>,
        medianHeight: CGFloat,
        context: ScanContext
    ) -> Double {
        let text = tidy(line.text)
        let normalized = MerchantLexicon.normalize(text)
        guard normalized.count >= 2, text.filter(\.isLetter).count >= 2 else { return 0 }
        if Keywords.noise.contains(normalized) { return 0 }
        if looksLikeStaffOrMerchantMeta(normalized) { return 0 }

        var score = 1.0
        if line.isTitle { score += 4 }

        let inHeaderBand: Bool
        if document.hasLayout {
            let median = medianHeight
            if median > 0 {
                let ratio = line.frame.height / median
                if ratio > 1.15 { score += min((ratio - 1) * 2.5, 2.5) }
            }
            // Receipts and invoices head the page with the merchant.
            if line.frame.midY < 0.22 {
                score += 3.5
                inHeaderBand = true
            } else if line.frame.midY < 0.35 {
                score += 1.5
                inHeaderBand = true
            } else if line.frame.midY < 0.45 {
                score += 0.5
                inHeaderBand = false
            } else {
                inHeaderBand = false
            }
        } else {
            inHeaderBand = line.index < 3
            if inHeaderBand { score += 1.5 }
        }

        if context.memory.canonicalTitle(for: text) != nil { score += 5 }

        // Lexicon helps identify known chains in the header. Mid-page SKUs
        // ("Indomie", "Caffe Latte") must not outrank the store name.
        if MerchantLexicon.category(for: text, type: .expense) != nil {
            score += inHeaderBand ? 3 : 0.25
        }

        if moneyLines.contains(line.index) { score -= 6 }
        if looksLikePricedLineItem(text) { score -= 4 }
        if text.filter(\.isNumber).count * 2 > text.count { score -= 6 }
        if normalized.count > 44 { score -= 3 }
        if contains(normalized, Keywords.metadata) { score -= 7 }
        return score
    }

    /// Transfer and QRIS confirmations name the payee under a "to" style label.
    private static func recipient(in document: ScannedDocument) -> String? {
        let rows = document.rows
        guard let labelRow = rows.firstIndex(where: { row in
            row.lines.contains { $0.text.range(of: recipientPrefix, options: [.regularExpression, .caseInsensitive]) != nil }
        }) else { return nil }

        for line in rows[labelRow].lines {
            if let range = line.text.range(of: recipientPrefix, options: [.regularExpression, .caseInsensitive]) {
                let candidate = String(line.text[range.upperBound...])
                if isName(candidate) { return tidy(candidate) }
            }
        }

        let sameRow = rows[labelRow].lines
            .map(\.text)
            .filter { !contains(MerchantLexicon.normalize($0), Keywords.recipient) }
        for candidate in sameRow where isName(candidate) {
            return tidy(candidate)
        }

        for row in rows.dropFirst(labelRow + 1).prefix(3) {
            for line in row.lines where isName(line.text) {
                return tidy(line.text)
            }
        }
        return nil
    }

    private static func isName(_ text: String) -> Bool {
        let tidied = tidy(text)
        let normalized = MerchantLexicon.normalize(tidied)
        guard normalized.count >= 3, normalized.count <= 44 else { return false }
        guard tidied.filter(\.isLetter).count >= 3 else { return false }
        guard tidied.filter(\.isNumber).count * 3 < tidied.count else { return false }
        guard !Keywords.noise.contains(normalized) else { return false }
        guard !looksLikeStaffOrMerchantMeta(normalized) else { return false }
        return !contains(normalized, Keywords.metadata)
    }

    private static func fallbackTitle(in document: ScannedDocument) -> String {
        document.lines
            .first { isName($0.text) }
            .map { tidy($0.text) } ?? "Expense"
    }

    /// Labels that introduce a transfer payee. Only consulted when the page already
    /// looks like a payment confirmation, so retail "Nama Kasir" never wins.
    private static let recipientPrefix =
        #"^\s*(tujuan|penerima|kepada|merchant|nama|to|recipient|payee|beneficiary|transfer ke|kirim ke)\b\s*[:\-]?\s*"#

    private static func looksLikeStaffOrMerchantMeta(_ normalized: String) -> Bool {
        contains(normalized, [
            "nama kasir", "kasir", "cashier", "merchant id", "terminal id",
            "id merchant", "mid", "tid",
        ])
    }

    /// Qty/price rows such as "Caffe Latte  28.000" are never the store name.
    private static func looksLikePricedLineItem(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.filter(\.isLetter).count >= 2 else { return false }
        return trimmed.range(
            of: #"[\d]{1,3}([.,]\d{3})+([.,]\d{2})?$|[\d]+[.,]\d{2}$"#,
            options: .regularExpression
        ) != nil
    }

    private static func tidy(_ text: String) -> String {
        text
            .replacingOccurrences(
                of: recipientPrefix,
                with: "",
                options: [.regularExpression, .caseInsensitive]
            )
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Type and date

    private static func transactionType(in document: ScannedDocument) -> TransactionType {
        let text = MerchantLexicon.normalize(document.transcript)
        if contains(text, Keywords.income), !contains(text, Keywords.expense) { return .income }
        return .expense
    }

    private static func bestDate(in document: ScannedDocument, context: ScanContext) -> Date? {
        let rows = document.rows
        let candidates = rows.enumerated().flatMap { index, row -> [(date: Date, score: Int)] in
            let dates = ScanDateParser.dates(in: row.text, notAfter: context.now)
            guard !dates.isEmpty else { return [] }
            var label = MerchantLexicon.normalize(row.text)
            if index > 0, ScanDateParser.dates(in: rows[index - 1].text, notAfter: context.now).isEmpty {
                label = MerchantLexicon.normalize(rows[index - 1].text + " " + row.text)
            }
            var score = 0
            if contains(label, Keywords.transactionDate) { score += 6 }
            if contains(label, Keywords.generalDate) { score += 2 }
            if contains(label, Keywords.nonTransactionDate) { score -= 8 }
            return dates.map { ($0, score) }
        }
        if let best = candidates.filter({ $0.score >= 0 }).max(by: {
            $0.score == $1.score ? $0.date < $1.date : $0.score < $1.score
        }) {
            return best.date
        }

        // Detectors are a fallback only when no row date was parsed. Otherwise an
        // expiry or due date rejected above could re-enter as the detected date.
        guard candidates.isEmpty else { return nil }
        let earliest = context.now.addingTimeInterval(-5 * 365 * 24 * 3600)
        return document.detectedDates.filter { $0 <= context.now && $0 >= earliest }.max()
    }

    // MARK: - Statements

    private static func statementDrafts(from document: ScannedDocument, context: ScanContext) -> [ScanDraft] {
        var drafts: [ScanDraft] = []
        let moneyByLine = Dictionary(grouping: document.money, by: \.lineIndex)
        let medianHeight = document.medianLineHeight

        for row in document.rows {
            let text = row.text
            guard let date = ScanDateParser.dates(in: text, notAfter: context.now).first else { continue }
            let normalized = MerchantLexicon.normalize(text)
            guard !contains(normalized, Keywords.nonTransactionDate),
                  !contains(normalized, Keywords.identifier) else { continue }
            let money = row.lines.flatMap { moneyByLine[$0.index] ?? [] }
            let scored = money.map { candidate in
                (money: candidate, score: amountScore(
                    candidate, in: document, rows: [row], rowIndex: 0,
                    medianHeight: medianHeight
                ))
            }
            guard let amount = scored.max(by: { $0.score < $1.score }), amount.score >= 0 else { continue }

            let title = tidy(statementTitle(in: text))
            guard !title.isEmpty else { continue }

            let type: TransactionType = contains(normalized, Keywords.income) ? .income : .expense
            drafts.append(
                ScanDraft(
                    title: context.memory.canonicalTitle(for: title) ?? title,
                    amount: amount.money.value,
                    type: type,
                    category: category(title: title, body: text, type: type, memory: context.memory),
                    date: date
                )
            )
        }
        return drafts
    }

    private static func statementTitle(in text: String) -> String {
        text
            .replacingOccurrences(of: ScanDateParser.pattern, with: " ", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: #"[\d][\d.,\s]*"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"(?i)\b(rp|idr|usd|eur|gbp)\b\.?"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"(?i)\b(debit|credit|kredit|saldo|balance)\b"#, with: " ", options: .regularExpression)
            .split(separator: " ")
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Keywords

    private static func contains(_ haystack: String, _ phrases: [String]) -> Bool {
        let padded = " " + haystack + " "
        return phrases.contains { padded.contains(" " + $0 + " ") }
    }

    private enum Keywords {
        static let grandTotal = [
            "grand total", "total bayar", "total pembayaran", "total belanja",
            "total harga", "total tagihan", "total transaksi", "total amount",
            "amount due", "amount paid", "total due", "jumlah bayar", "nominal transfer",
            "total akhir", "net total",
        ]
        static let total = [
            "total", "jumlah", "nominal", "amount", "dibayar", "paid", "payment",
            "bayar", "pembayaran", "sum", "due",
        ]
        static let subtotal = ["subtotal", "sub total", "jumlah barang", "item total"]
        static let charges = [
            "tax", "pajak", "ppn", "pb1", "service", "service charge", "svc", "biaya",
            "admin", "biaya admin", "admin fee", "fee", "ongkir", "shipping", "tip",
        ]
        static let discount = ["discount", "diskon", "potongan", "voucher", "promo", "hemat", "savings"]
        static let change = ["change", "kembali", "kembalian", "tunai", "cash", "bayar tunai"]
        static let balance = ["saldo", "balance", "sisa saldo", "poin", "point", "reward", "limit"]
        static let quantity = ["qty", "quantity", "pcs", "item", "harga satuan", "unit price"]
        static let success = ["berhasil", "success", "paid", "lunas", "completed", "selesai", "pembayaran berhasil"]
        static let identifier = [
            "no", "nomor", "no transaksi", "no. transaksi", "transaction id", "trx id",
            "ref", "reference", "referensi", "rekening", "account", "va", "virtual account",
            "npwp", "kartu", "card", "pan", "invoice no", "order id", "struk", "batch",
            "merchant id", "terminal", "approval",
        ]
        static let metadata = [
            "npwp", "telp", "telepon", "phone", "fax", "jl", "jalan", "street", "kasir",
            "cashier", "struk", "receipt", "invoice", "order", "ref", "reference",
            "no transaksi", "transaction id", "www", "http", "terima kasih", "thank you",
            "powered by", "member", "poin", "tanggal", "date", "time", "jam", "kode",
            "rekening", "account", "beneficiary", "pan", "ppn", "subtotal", "total",
            "tunai", "kembali", "qty", "berhasil", "success", "selesai", "pending",
            "alamat", "address", "npwpd", "kasir 1", "shift", "check in", "check out",
        ]
        static let recipient = ["tujuan", "penerima", "kepada", "recipient", "payee", "beneficiary", "to", "transfer ke", "kirim ke"]
        static let income = [
            "uang masuk", "dana masuk", "diterima", "received", "credit", "kredit",
            "gaji", "salary", "pemasukan", "penerimaan", "refund", "cashback", "masuk",
        ]
        static let expense = [
            "uang keluar", "dana keluar", "pembayaran", "payment", "pembelian",
            "purchase", "debit", "keluar", "total belanja", "qris",
        ]
        static let transactionDate = [
            "tanggal transaksi", "tgl transaksi", "transaction date", "tanggal pembayaran",
            "payment date", "paid on", "waktu transaksi", "tanggal transfer",
        ]
        static let generalDate = ["tanggal", "date", "tgl"]
        static let nonTransactionDate = [
            "berlaku sampai", "valid until", "expiry", "expires", "expired",
            "jatuh tempo", "due date", "tanggal cetak", "printed on",
        ]
        static let noise: Set<String> = [
            "qr", "qris", "ok", "rp", "idr", "berhasil", "success", "struk", "receipt",
            "total", "subtotal", "tunai", "cash", "kembali", "transfer", "tujuan",
            "dari", "from", "to", "detail", "selesai", "done", "bca", "bri", "bni",
            "mandiri", "gopay", "ovo", "dana", "shopeepay", "linkaja",
        ]
    }
}

enum ScanDateParser {
    static let pattern =
        #"\b(\d{1,2}[/\-.]\d{1,2}[/\-.]\d{2,4}|\d{4}[/\-.]\d{2}[/\-.]\d{2}|\d{1,2}\s+(jan|feb|mar|apr|mei|may|jun|jul|agu|aug|sep|okt|oct|nov|des|dec)[a-z]*\.?\s+\d{2,4})\b"#

    private static let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive)

    static func dates(in text: String, notAfter limit: Date) -> [Date] {
        guard let regex else { return [] }
        let range = NSRange(text.startIndex..., in: text)
        let earliest = limit.addingTimeInterval(-5 * 365 * 24 * 3600)

        return regex.matches(in: text, range: range).compactMap { match in
            guard let matched = Range(match.range(at: 1), in: text) else { return nil }
            guard let date = date(from: String(text[matched])) else { return nil }
            return (date <= limit && date >= earliest) ? date : nil
        }
    }

    static func date(from raw: String) -> Date? {
        let value = raw.lowercased().split(whereSeparator: \.isWhitespace).map { token in
            let key = token.trimmingCharacters(in: CharacterSet(charactersIn: "."))
            return monthNames[key] ?? String(token)
        }.joined(separator: " ")
        guard !value.isEmpty else { return nil }
        for formatter in formatters {
            if let date = formatter.date(from: value),
               Calendar(identifier: .gregorian).component(.year, from: date) >= 1900 { return date }
        }
        if value.count > 10, let date = date(from: String(value.prefix(10))) { return date }
        return nil
    }

    private static let monthNames = [
        "jan": "january", "januari": "january", "feb": "february", "februari": "february",
        "mar": "march", "maret": "march", "apr": "april", "mei": "may",
        "jun": "june", "juni": "june", "jul": "july", "juli": "july",
        "agu": "august", "agustus": "august", "aug": "august", "sep": "september",
        "okt": "october", "oktober": "october", "oct": "october", "nov": "november",
        "des": "december", "desember": "december", "dec": "december",
    ]

    static let isoFormatter: DateFormatter = formatter("yyyy-MM-dd")

    private static let formatters: [DateFormatter] = [
        "yyyy-MM-dd",
        "yyyy-MM-dd HH:mm:ss",
        "yyyy/MM/dd",
        "yyyy.MM.dd",
        "dd/MM/yyyy",
        "d/M/yyyy",
        "dd-MM-yyyy",
        "d-M-yyyy",
        "dd.MM.yyyy",
        "d.M.yyyy",
        "dd/MM/yy",
        "d/M/yy",
        "dd-MM-yy",
        "dd.MM.yy",
        "d MMM yy",
        "d MMMM yy",
        "dd MMM yyyy",
        "d MMM yyyy",
        "dd MMMM yyyy",
        "d MMMM yyyy",
    ].map(formatter)

    private static func formatter(_ format: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = format
        return formatter
    }
}
