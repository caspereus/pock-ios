//
//  NetWorthAsset.swift
//  Pock
//

import Foundation
import SwiftUI

enum AssetKind: String, Codable, CaseIterable, Identifiable {
    case cash
    case stock
    case crypto
    case property
    case vehicle
    case gold
    case other
    case debt

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cash: L10n.string("Cash")
        case .stock: L10n.string("Stock")
        case .crypto: L10n.string("Crypto")
        case .property: L10n.string("Property")
        case .vehicle: L10n.string("Vehicle")
        case .gold: L10n.string("Gold")
        case .other: L10n.string("Other")
        case .debt: L10n.string("Debt")
        }
    }

    var imageName: String {
        "asset-\(rawValue)"
    }

    var color: Color {
        switch self {
        case .cash: Color(red: 0.22, green: 0.78, blue: 0.55)
        case .stock: Color(red: 0.04, green: 0.52, blue: 1.0)
        case .crypto: Color(red: 0.70, green: 0.35, blue: 0.80)
        case .property: Color(red: 0.25, green: 0.50, blue: 0.90)
        case .vehicle: Color(red: 0.45, green: 0.50, blue: 0.60)
        case .gold: Color(red: 0.95, green: 0.70, blue: 0.22)
        case .other: Color(red: 0.55, green: 0.58, blue: 0.62)
        case .debt: Color(red: 0.95, green: 0.38, blue: 0.38)
        }
    }

    var isLiability: Bool { self == .debt }

    var usesUnits: Bool {
        switch self {
        case .stock, .crypto: true
        default: false
        }
    }

    var quantityLabel: String {
        switch self {
        case .stock: "Shares"
        case .crypto: "Amount"
        default: "Quantity"
        }
    }

    var priceLabel: String {
        switch self {
        case .stock: "Price per share"
        case .crypto: "Price per unit"
        default: "Price"
        }
    }

    var namePlaceholder: String {
        switch self {
        case .cash: "e.g. Tabungan"
        case .stock: "e.g. BBCA"
        case .crypto: "e.g. Bitcoin"
        case .property: "e.g. Apartemen"
        case .vehicle: "e.g. Motor"
        case .gold: "e.g. Emas 5gr"
        case .other: "Asset name"
        case .debt: "e.g. KPR"
        }
    }
}

struct NetWorthAsset: Identifiable, Codable, Equatable {
    var id: UUID
    var name: String
    var kind: AssetKind
    var quantity: Double
    var pricePerUnit: Double
    var note: String
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        kind: AssetKind,
        quantity: Double = 1,
        pricePerUnit: Double,
        note: String = "",
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.name = name
        self.kind = kind
        self.quantity = quantity
        self.pricePerUnit = pricePerUnit
        self.note = note
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var currentValue: Double {
        max(quantity * pricePerUnit, 0)
    }

    var signedValue: Double {
        kind.isLiability ? -currentValue : currentValue
    }
}
