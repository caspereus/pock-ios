//
//  AppMoneyText.swift
//  Pock
//

import SwiftUI

enum AppMoneyStyle {
    /// Primary hero amount on pages (32pt bold rounded).
    case hero
    /// Insight / summary card primary amount (28pt medium rounded).
    case card
    /// Secondary large value (22pt bold).
    case display
    /// Row / metric amount (15pt semibold rounded).
    case amount
    /// Bold row amount (15pt bold rounded).
    case amountBold
    /// Large transaction-entry display (custom size).
    case entry(size: CGFloat)

    /// Label above or beside a card amount — `headline` medium, never footnote.
    static let cardTitleSize: CGFloat = AppType.headline
    static let cardTitleWeight: Font.Weight = .medium

    var size: CGFloat {
        switch self {
        case .hero: AppType.hero
        case .card: 28
        case .display: AppType.display
        case .amount, .amountBold: AppType.amount
        case .entry(let size): size
        }
    }

    var weight: Font.Weight {
        switch self {
        case .hero, .display, .amountBold: .bold
        case .card: .medium
        case .amount: .semibold
        case .entry: .bold
        }
    }

    var design: Font.Design {
        switch self {
        case .display: .default
        default: .rounded
        }
    }
}

/// Standardized money typography with numeric transition and optional privacy.
struct AppMoneyText: View {
    let text: String
    var style: AppMoneyStyle = .amount
    var color: Color = AppTheme.textPrimary
    var privacySensitive: Bool = true
    var lineLimit: Int? = 1
    var minimumScaleFactor: CGFloat = 0.7

    var body: some View {
        Text(text)
            .font(.app(size: style.size, weight: style.weight, design: style.design))
            .foregroundStyle(color)
            .lineLimit(lineLimit)
            .minimumScaleFactor(minimumScaleFactor)
            .contentTransition(.numericText())
            .privacySensitive(privacySensitive)
    }
}
