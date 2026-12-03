//
//  Transaction.swift
//  Pock
//

import Foundation
import SwiftUI

enum TransactionType: String, Codable, CaseIterable, Identifiable {
    case expense
    case income

    var id: String { rawValue }

    var title: String {
        switch self {
        case .expense: L10n.string("Expense")
        case .income: L10n.string("Income")
        }
    }

    var imageName: String {
        "type-\(rawValue)"
    }

    var icon: AppIconName {
        switch self {
        case .expense: .arrowUp
        case .income: .arrowDown
        }
    }

    var tint: Color {
        switch self {
        case .expense: AppTheme.expense
        case .income: AppTheme.income
        }
    }

    var saveTint: Color {
        switch self {
        case .income: AppTheme.income
        case .expense: AppTheme.accent
        }
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        switch raw {
        case "expense", "bill":
            self = .expense
        case "income":
            self = .income
        default:
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Unknown TransactionType \(raw)"
            )
        }
    }
}

enum SpendCategory: String, Codable, CaseIterable, Identifiable {
    case food
    case coffee
    case transport
    case shopping
    case bills
    case entertainment
    case health
    case salary
    case freelance
    case bonus
    case investment
    case gift
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .food: L10n.string("Food")
        case .coffee: L10n.string("Coffee")
        case .transport: L10n.string("Transport")
        case .shopping: L10n.string("Shopping")
        case .bills: L10n.string("Bills")
        case .entertainment: L10n.string("Entertainment")
        case .health: L10n.string("Health")
        case .salary: L10n.string("Salary")
        case .freelance: L10n.string("Freelance")
        case .bonus: L10n.string("Bonus")
        case .investment: L10n.string("Investment")
        case .gift: L10n.string("Gift")
        case .other: L10n.string("Other")
        }
    }

    var imageName: String {
        "category-\(rawValue)"
    }

    /// Category accent colors — 3-token palette matching flat category icons.
    /// warm `#F28C33` · accent `#0A85FF` · income `#269E6B`
    var rgb: (Double, Double, Double) {
        switch self {
        case .food, .coffee, .shopping, .bills, .entertainment:
            (0.949, 0.549, 0.200) // warm #F28C33
        case .transport, .health, .other:
            (0.039, 0.522, 1.000) // accent #0A85FF
        case .salary, .freelance, .bonus, .investment, .gift:
            (0.149, 0.620, 0.420) // income #269E6B
        }
    }

    var color: Color {
        let value = rgb
        return Color(red: value.0, green: value.1, blue: value.2)
    }

    static func defaults(for type: TransactionType) -> [SpendCategory] {
        switch type {
        case .expense:
            [.food, .coffee, .transport, .shopping, .bills, .entertainment, .health, .other]
        case .income:
            [.salary, .freelance, .bonus, .investment, .gift, .other]
        }
    }
}

struct RecentMerchant: Identifiable, Equatable, Hashable {
    var title: String
    var amount: Double

    var id: String { title.lowercased() }
}

struct Transaction: Identifiable, Codable, Equatable {
    var id: UUID
    var title: String
    var amount: Double
    var type: TransactionType
    var category: SpendCategory
    var date: Date
    var note: String
    var recurringID: UUID?
    var tripID: UUID?
    /// Optional account this transaction is paid from / received to.
    var accountID: UUID?

    init(
        id: UUID = UUID(),
        title: String,
        amount: Double,
        type: TransactionType,
        category: SpendCategory,
        date: Date = .now,
        note: String = "",
        recurringID: UUID? = nil,
        tripID: UUID? = nil,
        accountID: UUID? = nil
    ) {
        self.id = id
        self.title = title
        self.amount = amount
        self.type = type
        self.category = category
        self.date = date
        self.note = note
        self.recurringID = recurringID
        self.tripID = tripID
        self.accountID = accountID
    }

    enum CodingKeys: String, CodingKey {
        case id, title, amount, type, category, date, note, recurringID, tripID, accountID
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        amount = try container.decode(Double.self, forKey: .amount)
        type = try container.decode(TransactionType.self, forKey: .type)
        category = try container.decode(SpendCategory.self, forKey: .category)
        date = try container.decode(Date.self, forKey: .date)
        note = try container.decodeIfPresent(String.self, forKey: .note) ?? ""
        recurringID = try container.decodeIfPresent(UUID.self, forKey: .recurringID)
        tripID = try container.decodeIfPresent(UUID.self, forKey: .tripID)
        accountID = try container.decodeIfPresent(UUID.self, forKey: .accountID)
    }

    var countsAsSpending: Bool {
        type == .expense
    }

    var appearsInActivity: Bool {
        true
    }

    var signedAmount: Double {
        switch type {
        case .income: amount
        case .expense: -amount
        }
    }

    var amountTint: Color {
        switch type {
        case .income: AppTheme.income
        case .expense: AppTheme.textPrimary
        }
    }

    func signedAmountText(_ formatted: String) -> String {
        switch type {
        case .income: "+\(formatted)"
        case .expense: "-\(formatted)"
        }
    }

    func matches(_ type: TransactionType) -> Bool {
        switch type {
        case .expense: countsAsSpending
        case .income: self.type == .income
        }
    }
}

struct TransactionDayGroup: Identifiable, Equatable {
    var id: Date { day }
    let day: Date
    let transactions: [Transaction]

    var netAmount: Double {
        transactions.reduce(0) { $0 + $1.signedAmount }
    }

    func title(relativeTo now: Date = .now, calendar: Calendar = .current) -> String {
        if calendar.isDateInToday(day) { return "Today" }
        if calendar.isDateInYesterday(day) { return "Yesterday" }
        if calendar.isDate(day, equalTo: now, toGranularity: .year) {
            return day.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
        }
        return day.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).year())
    }
}

extension Sequence where Element == Transaction {
    func groupedByDay(calendar: Calendar = .current) -> [TransactionDayGroup] {
        Dictionary(grouping: Array(self)) { calendar.startOfDay(for: $0.date) }
            .map { TransactionDayGroup(day: $0.key, transactions: $0.value) }
            .sorted { $0.day > $1.day }
    }
}
