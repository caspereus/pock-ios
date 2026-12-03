//
//  ScanDraft.swift
//  Pock
//

import Foundation

/// Which labeling path produced a scan draft (rules, on-device model, or cloud).
enum ScanLabelEngine: Equatable, Sendable {
    case onDevice
    case appleIntelligence
    case cloud

    var reviewCaption: String {
        switch self {
        case .onDevice:
            "Labeled on this iPhone"
        case .appleIntelligence:
            "Labeled with Apple Intelligence"
        case .cloud:
            "Labeled with cloud"
        }
    }
}

struct ScanDraft: Identifiable, Equatable {
    var id = UUID()
    var title: String
    var amount: Double
    var type: TransactionType
    var category: SpendCategory
    var date: Date
    var note: String
    var isSelected = true
    /// How title/category were labeled. Financial fields stay OCR/rules-backed.
    var labelEngine: ScanLabelEngine = .onDevice

    var canSave: Bool {
        amount > 0 && !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var transaction: Transaction {
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return Transaction(
            title: trimmedTitle,
            amount: amount,
            type: type,
            category: category,
            date: date,
            note: trimmedNote
        )
    }

    init(transaction: Transaction) {
        title = transaction.title
        amount = transaction.amount
        type = transaction.type
        category = transaction.category
        date = transaction.date
        note = transaction.note
    }

    init(
        title: String,
        amount: Double,
        type: TransactionType,
        category: SpendCategory,
        date: Date,
        note: String = ""
    ) {
        self.title = title
        self.amount = amount
        self.type = type
        self.category = category
        self.date = date
        self.note = note
    }
}
