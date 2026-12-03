//
//  ProHeaderStyle.swift
//  Pock
//

import SwiftUI
import UIKit

enum ProHeaderStyle: String, CaseIterable, Identifiable {
    case standard
    case graphite
    case teal
    case indigo
    case ember
    case forest

    /// Retired styles — kept so older UserDefaults values still decode.
    case violet
    case pink
    case amber
    case midnight
    case ocean
    case pockBlue

    static let allCases: [ProHeaderStyle] = [
        .standard,
        .teal,
        .graphite,
        .indigo,
        .ember,
        .forest
    ]

    var id: String { rawValue }

    var title: String {
        switch resolved {
        case .standard: L10n.string("Pock Blue")
        case .graphite: L10n.string("Graphite")
        case .teal: L10n.string("Teal")
        case .indigo: L10n.string("Indigo")
        case .ember: L10n.string("Ember")
        case .forest: L10n.string("Forest")
        case .violet, .pink, .amber, .midnight, .ocean, .pockBlue: L10n.string("Pock Blue")
        }
    }

    var isFree: Bool {
        switch resolved {
        case .standard, .teal: true
        case .graphite, .indigo, .ember, .forest: false
        case .violet, .pink, .amber, .midnight, .ocean, .pockBlue: true
        }
    }

    var themeTint: Color { top }

    /// Flat fill used for the Home header wash. Adapts for light and dark.
    var top: Color {
        switch resolved {
        case .standard:
            AppTheme.accent
        case .graphite:
            Color(uiColor: .headerTheme(
                light: UIColor(red: 0.16, green: 0.18, blue: 0.22, alpha: 1),
                dark: UIColor(red: 0.28, green: 0.30, blue: 0.34, alpha: 1)
            ))
        case .teal:
            Color(uiColor: .headerTheme(
                light: UIColor(red: 0.08, green: 0.52, blue: 0.56, alpha: 1),
                dark: UIColor(red: 0.14, green: 0.62, blue: 0.66, alpha: 1)
            ))
        case .indigo:
            Color(uiColor: .headerTheme(
                light: UIColor(red: 0.36, green: 0.34, blue: 0.88, alpha: 1),
                dark: UIColor(red: 0.46, green: 0.44, blue: 0.96, alpha: 1)
            ))
        case .ember:
            Color(uiColor: .headerTheme(
                light: UIColor(red: 0.78, green: 0.28, blue: 0.26, alpha: 1),
                dark: UIColor(red: 0.88, green: 0.36, blue: 0.34, alpha: 1)
            ))
        case .forest:
            Color(uiColor: .headerTheme(
                light: UIColor(red: 0.14, green: 0.48, blue: 0.38, alpha: 1),
                dark: UIColor(red: 0.20, green: 0.58, blue: 0.46, alpha: 1)
            ))
        case .violet, .pink, .amber, .midnight, .ocean, .pockBlue:
            AppTheme.accent
        }
    }

    var bottom: Color { top }

    var glow: Color { top }

    var hairline: Color { Color.white.opacity(0.28) }

    /// Maps retired styles onto the current flat palette.
    var resolved: ProHeaderStyle {
        switch self {
        case .pockBlue: .standard
        case .midnight: .graphite
        case .ocean: .teal
        case .violet: .indigo
        case .pink, .amber: .ember
        default: self
        }
    }

    var wash: some View {
        top
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    var overlay: some View {
        EmptyView()
    }

    var backdrop: some View {
        wash
            .clipped()
    }
}

private extension UIColor {
    static func headerTheme(light: UIColor, dark: UIColor) -> UIColor {
        UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        }
    }
}
