//
//  TransactionCSV.swift
//  Pock
//

import Foundation
import CoreTransferable
import UniformTypeIdentifiers

enum CSVError: LocalizedError {
    case empty
    case missingColumns
    case noValidRows
    case unreadable

    var errorDescription: String? {
        switch self {
        case .empty:
            "The CSV file is empty."
        case .missingColumns:
            "The CSV needs title and amount columns."
        case .noValidRows:
            "No valid transactions were found in that CSV."
        case .unreadable:
            "Couldn't read that file."
        }
    }
}

struct CSVImportResult {
    var transactions: [Transaction]
    var skipped: Int
}

enum TransactionCSV {
    static let header = ["id", "date", "title", "amount", "type", "category", "note", "recurring_id", "trip_id"]

    static func export(_ transactions: [Transaction]) -> String {
        var lines = [header.joined(separator: ",")]
        for transaction in transactions.sorted(by: { $0.date > $1.date }) {
            let fields = [
                escape(transaction.id.uuidString),
                escape(dateString(transaction.date)),
                escape(transaction.title),
                escape(amountString(transaction.amount)),
                escape(transaction.type.rawValue),
                escape(transaction.category.rawValue),
                escape(transaction.note),
                escape(transaction.recurringID?.uuidString ?? ""),
                escape(transaction.tripID?.uuidString ?? ""),
            ]
            lines.append(fields.joined(separator: ","))
        }
        return "\u{FEFF}" + lines.joined(separator: "\r\n") + "\r\n"
    }

    static func decode(_ text: String) throws -> CSVImportResult {
        let rows = parseRows(stripBOM(text))
        guard let headerRow = rows.first else { throw CSVError.empty }

        let columns = columnMap(headerRow)
        guard columns["title"] != nil, columns["amount"] != nil else {
            throw CSVError.missingColumns
        }

        var imported: [Transaction] = []
        var skipped = 0

        for row in rows.dropFirst() {
            if row.allSatisfy({ $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
                continue
            }
            if let transaction = transaction(from: row, columns: columns) {
                imported.append(transaction)
            } else {
                skipped += 1
            }
        }

        guard !imported.isEmpty else { throw CSVError.noValidRows }
        return CSVImportResult(transactions: imported, skipped: skipped)
    }

    private static func transaction(from row: [String], columns: [String: Int]) -> Transaction? {
        func field(_ key: String) -> String {
            guard let index = columns[key], index < row.count else { return "" }
            return row[index].trimmingCharacters(in: .whitespacesAndNewlines)
        }

        let title = field("title")
        guard !title.isEmpty, let amount = parseAmount(field("amount")), amount > 0 else {
            return nil
        }

        let type = parseType(field("type")) ?? .expense
        let category = parseCategory(field("category"), type: type)
        let date = parseDate(field("date")) ?? .now
        let note = field("note")
        let id = UUID(uuidString: field("id")) ?? UUID()
        let recurringID = UUID(uuidString: field("recurring_id"))
        let tripID = UUID(uuidString: field("trip_id"))

        return Transaction(
            id: id,
            title: title,
            amount: amount,
            type: type,
            category: category,
            date: date,
            note: note,
            recurringID: recurringID,
            tripID: tripID
        )
    }

    private static func columnMap(_ header: [String]) -> [String: Int] {
        var map: [String: Int] = [:]
        for (index, raw) in header.enumerated() {
            let key = normalizeHeader(raw)
            switch key {
            case "id", "uuid":
                map["id"] = index
            case "date", "time", "datetime", "timestamp":
                map["date"] = index
            case "title", "name", "description", "desc":
                map["title"] = index
            case "amount", "value", "sum":
                map["amount"] = index
            case "type", "transactiontype", "transaction_type":
                map["type"] = index
            case "category", "cat":
                map["category"] = index
            case "note", "notes", "memo", "comment":
                map["note"] = index
            case "recurringid", "recurring_id", "recurring":
                map["recurring_id"] = index
            case "tripid", "trip_id", "trip":
                map["trip_id"] = index
            default:
                break
            }
        }
        return map
    }

    private static func normalizeHeader(_ raw: String) -> String {
        stripBOM(raw)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "-", with: "")
    }

    private static func parseType(_ raw: String) -> TransactionType? {
        switch raw.lowercased() {
        case "expense", "debit", "out", "spend", "spending", "bill", "bills", "invoice":
            .expense
        case "income", "credit", "in":
            .income
        default:
            TransactionType(rawValue: raw.lowercased())
        }
    }

    private static func parseCategory(_ raw: String, type: TransactionType) -> SpendCategory {
        let key = raw.lowercased()
        if let match = SpendCategory(rawValue: key) {
            return match
        }
        if let match = SpendCategory.allCases.first(where: { $0.title.lowercased() == key }) {
            return match
        }
        return OnDeviceTransactionParser.guessCategory(from: key, type: type)
    }

    private static func parseAmount(_ raw: String) -> Double? {
        var cleaned = raw
            .replacingOccurrences(of: "Rp", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: "$", with: "")
            .replacingOccurrences(of: " ", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        if let value = Double(cleaned) {
            return abs(value)
        }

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
        }

        return Double(cleaned).map(abs)
    }

    private static func parseDate(_ raw: String) -> Date? {
        guard !raw.isEmpty else { return nil }

        if let date = isoFormatter.date(from: raw) {
            return date
        }
        if let date = isoNoFractional.date(from: raw) {
            return date
        }
        for formatter in dateFormatters {
            if let date = formatter.date(from: raw) {
                return date
            }
        }
        return nil
    }

    private static func dateString(_ date: Date) -> String {
        exportDateFormatter.string(from: date)
    }

    private static func amountString(_ amount: Double) -> String {
        if amount.rounded() == amount {
            return String(Int(amount))
        }
        return String(amount)
    }

    private static func escape(_ value: String) -> String {
        if value.contains(",") || value.contains("\"") || value.contains("\n") || value.contains("\r") {
            return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return value
    }

    private static func stripBOM(_ text: String) -> String {
        if text.hasPrefix("\u{FEFF}") {
            return String(text.dropFirst())
        }
        return text
    }

    private static func parseRows(_ text: String) -> [[String]] {
        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var inQuotes = false
        let chars = Array(text)
        var index = 0

        func pushField() {
            row.append(field)
            field = ""
        }

        func pushRow() {
            pushField()
            if row.contains(where: { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
                rows.append(row)
            }
            row = []
        }

        while index < chars.count {
            let character = chars[index]
            if inQuotes {
                if character == "\"" {
                    if index + 1 < chars.count, chars[index + 1] == "\"" {
                        field.append("\"")
                        index += 1
                    } else {
                        inQuotes = false
                    }
                } else {
                    field.append(character)
                }
            } else {
                switch character {
                case "\"":
                    inQuotes = true
                case ",":
                    pushField()
                case "\n":
                    pushRow()
                case "\r":
                    break
                default:
                    field.append(character)
                }
            }
            index += 1
        }

        if !field.isEmpty || !row.isEmpty {
            pushRow()
        }

        return rows
    }

    private static let exportDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter
    }()

    private static let dateFormatters: [DateFormatter] = {
        ["yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd", "dd/MM/yyyy", "MM/dd/yyyy"].map { format in
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = .current
            formatter.dateFormat = format
            return formatter
        }
    }()

    private static let isoFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    private static let isoNoFractional: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()
}

struct TransactionsCSVFile: Transferable {
    let filename: String
    let text: String

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .commaSeparatedText) { file in
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(file.filename)
            if FileManager.default.fileExists(atPath: url.path) {
                try FileManager.default.removeItem(at: url)
            }
            try file.text.write(to: url, atomically: true, encoding: .utf8)
            return SentTransferredFile(url)
        }
    }
}

