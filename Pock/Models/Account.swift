//
//  Account.swift
//  Pock
//

import Foundation
import SwiftUI

enum AccountType: String, Codable, CaseIterable, Identifiable {
    case bank
    case ewallet
    case cash
    case creditCard
    case investment
    case crypto
    case gold
    case property
    case debt
    case savings
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .bank: L10n.string("Bank")
        case .ewallet: L10n.string("E-wallet")
        case .cash: L10n.string("Cash")
        case .creditCard: L10n.string("Credit Card")
        case .investment: L10n.string("Investment")
        case .crypto: L10n.string("Crypto")
        case .gold: L10n.string("Gold")
        case .property: L10n.string("Property")
        case .debt: L10n.string("Debt")
        case .savings: L10n.string("Savings")
        case .other: L10n.string("Other")
        }
    }

    /// Compact filter chips on the Accounts overview.
    var filterTitle: String {
        switch self {
        case .creditCard: L10n.string("Credit")
        default: title
        }
    }

    var icon: AppIconName {
        switch self {
        case .bank, .savings: .buildingBank
        case .ewallet: .wallet
        case .cash: .cash
        case .creditCard, .debt: .number
        case .investment, .crypto, .gold: .star
        case .property: .buildingBank
        case .other: .dotsCircle
        }
    }

    var isLiability: Bool {
        switch self {
        case .creditCard, .debt: true
        default: false
        }
    }

    /// Types offered in the compact Add Account sheet.
    static var addFlowCases: [AccountType] {
        [.bank, .ewallet, .cash, .creditCard, .other]
    }

    /// Overview filter chips (plus All handled separately).
    static var filterCases: [AccountType] {
        [.bank, .ewallet, .cash, .creditCard, .other]
    }

    func matchesFilter(_ filter: AccountType) -> Bool {
        if filter == .other {
            switch self {
            case .bank, .ewallet, .cash, .creditCard:
                return false
            default:
                return true
            }
        }
        return self == filter
    }
}

/// Legacy provider codes retained so older backups still decode.
enum AccountProvider: String, Codable {
    case bca, bri, mandiri, bni, cimbNiaga, jago, blu, seabank, jenius
    case permata, danamon, ocbc, btn, maybankID, bankMega
    case gopay, ovo, dana, shopeepay, linkaja, isaku
    case paypal, wise, revolut, cashapp, venmo, appleCash, alipay, wechatPay, monzo, n26
}

struct Account: Identifiable, Codable, Equatable {
    var id: UUID
    var name: String
    var type: AccountType
    var provider: AccountProvider?
    var currencyCode: String
    var balance: Double
    var isMain: Bool
    var includeInNetWorth: Bool
    var note: String
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        type: AccountType,
        provider: AccountProvider? = nil,
        currencyCode: String = "IDR",
        balance: Double = 0,
        isMain: Bool = false,
        includeInNetWorth: Bool = true,
        note: String = "",
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.name = name
        self.type = type
        self.provider = provider
        self.currencyCode = currencyCode
        self.balance = balance
        self.isMain = isMain
        self.includeInNetWorth = includeInNetWorth
        self.note = note
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var isLiability: Bool { type.isLiability }

    var signedNetWorthValue: Double {
        guard includeInNetWorth else { return 0 }
        return isLiability ? -abs(balance) : balance
    }

    var typeSubtitle: String {
        "\(type.title) · \(currencyCode)"
    }

    var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        return type.title
    }

    /// One or two letters for list / detail avatars.
    var initials: String {
        let trimmed = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "?" }

        let words = trimmed.split { $0.isWhitespace || $0 == "-" }.filter { !$0.isEmpty }
        if words.count >= 2 {
            let first = words[0].first.map(String.init) ?? ""
            let second = words[1].first.map(String.init) ?? ""
            return (first + second).uppercased()
        }

        return String(trimmed.prefix(2)).uppercased()
    }
}

struct AccountTransfer: Identifiable, Codable, Equatable {
    var id: UUID
    var fromAccountID: UUID
    var toAccountID: UUID
    var amount: Double
    var date: Date
    var note: String

    init(
        id: UUID = UUID(),
        fromAccountID: UUID,
        toAccountID: UUID,
        amount: Double,
        date: Date = .now,
        note: String = ""
    ) {
        self.id = id
        self.fromAccountID = fromAccountID
        self.toAccountID = toAccountID
        self.amount = amount
        self.date = date
        self.note = note
    }
}

enum AccountFilter: String, CaseIterable, Identifiable {
    case all
    case bank
    case ewallet
    case cash
    case credit
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: L10n.string("All")
        case .bank: L10n.string("Bank")
        case .ewallet: L10n.string("E-wallet")
        case .cash: L10n.string("Cash")
        case .credit: L10n.string("Credit")
        case .other: L10n.string("Other")
        }
    }

    func matches(_ account: Account) -> Bool {
        switch self {
        case .all: true
        case .bank: account.type == .bank
        case .ewallet: account.type == .ewallet
        case .cash: account.type == .cash
        case .credit: account.type == .creditCard
        case .other: account.type.matchesFilter(.other)
        }
    }
}
