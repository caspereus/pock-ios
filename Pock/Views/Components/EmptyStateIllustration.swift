//
//  EmptyStateIllustration.swift
//  Pock
//

import Foundation

/// Full-page empty-state art keyed to a feature. Asset catalog entries use
/// light + dark luminosity appearances (`empty-*` / `empty-*-dark`).
enum EmptyStateIllustration: String, CaseIterable, Sendable {
    case transactions
    case accounts
    case goals
    case budget
    case netWorth = "net-worth"
    case recurring
    case notifications
    case search
    case insight

    var assetName: String {
        switch self {
        case .transactions: "empty-history"
        default: "empty-\(rawValue)"
        }
    }
}
