//
//  AppTheme.swift
//  Pock
//

import SwiftUI
import UIKit

enum AppTheme {
    static let accent = Color(red: 0.04, green: 0.52, blue: 1.0)
    static let accentDeep = Color(red: 0.08, green: 0.28, blue: 0.72)
    static let splashTop = Color(red: 0.251, green: 0.541, blue: 0.890)
    static let splashMid = Color(red: 0.188, green: 0.427, blue: 0.847)
    static let splashBottom = Color(red: 0.141, green: 0.333, blue: 0.808)
    static let tripSplashTop = Color(red: 0.22, green: 0.66, blue: 0.72)
    static let tripSplashMid = Color(red: 0.12, green: 0.48, blue: 0.56)
    static let tripSplashBottom = Color(red: 0.07, green: 0.34, blue: 0.44)
    static let accentSoft = Color(uiColor: .theme(
        light: UIColor(red: 0.04, green: 0.52, blue: 1.0, alpha: 0.12),
        dark: UIColor(red: 0.04, green: 0.52, blue: 1.0, alpha: 0.18)
    ))
    static let income = Color(uiColor: .theme(
        light: UIColor(red: 0.08, green: 0.62, blue: 0.42, alpha: 1),
        dark: UIColor(red: 0.22, green: 0.78, blue: 0.55, alpha: 1)
    ))
    static let expense = Color(uiColor: .theme(
        light: UIColor(red: 0.86, green: 0.28, blue: 0.30, alpha: 1),
        dark: UIColor(red: 0.95, green: 0.38, blue: 0.38, alpha: 1)
    ))
    static let expenseSoft = Color(uiColor: .theme(
        light: UIColor(red: 0.86, green: 0.28, blue: 0.30, alpha: 0.12),
        dark: UIColor(red: 0.95, green: 0.38, blue: 0.38, alpha: 0.18)
    ))
    static let caution = Color(uiColor: .theme(
        light: UIColor(red: 0.82, green: 0.55, blue: 0.08, alpha: 1),
        dark: UIColor(red: 0.95, green: 0.70, blue: 0.25, alpha: 1)
    ))
    // Soft charcoal canvas (not OLED pure black) so amount-entry and form
    // screens match the rest of the app. Cards / keys sit one step above.
    static let background = Color(uiColor: .theme(
        light: .white,
        dark: .secondarySystemGroupedBackground
    ))
    static let surface = Color(uiColor: .theme(
        light: UIColor(white: 0.985, alpha: 1),
        dark: .tertiarySystemGroupedBackground
    ))
    static let inputSurface = Color(uiColor: .theme(
        light: UIColor(red: 0.945, green: 0.951, blue: 0.960, alpha: 1),
        dark: .tertiarySystemGroupedBackground
    ))
    static let textPrimary = Color(uiColor: .theme(
        light: UIColor(red: 0.10, green: 0.11, blue: 0.13, alpha: 1),
        dark: UIColor(red: 0.95, green: 0.96, blue: 0.98, alpha: 1)
    ))
    static let textSecondary = Color(uiColor: .theme(
        light: UIColor(red: 0.42, green: 0.45, blue: 0.50, alpha: 1),
        dark: UIColor(red: 0.62, green: 0.66, blue: 0.72, alpha: 1)
    ))
    static let divider = Color(.separator)
    static let track = Color(.tertiarySystemFill)
    static let inset = Color(uiColor: .theme(
        light: UIColor(white: 0.94, alpha: 1),
        dark: UIColor(white: 0.16, alpha: 1)
    ))
    static let insetDeep = Color(uiColor: .theme(
        light: UIColor(white: 0.90, alpha: 1),
        dark: UIColor(white: 0.10, alpha: 1)
    ))
    static let gridLine = Color(uiColor: .theme(
        light: UIColor.black.withAlphaComponent(0.07),
        dark: UIColor.white.withAlphaComponent(0.09)
    ))
    static let chartCurrent = Color(uiColor: .theme(
        light: UIColor(red: 0.06, green: 0.60, blue: 0.47, alpha: 1),
        dark: UIColor(red: 0.18, green: 0.72, blue: 0.58, alpha: 1)
    ))
    static let chartPrevious = Color(uiColor: .theme(
        light: UIColor(white: 0.72, alpha: 1),
        dark: UIColor(white: 0.38, alpha: 1)
    ))
    static let chartHatch = Color(uiColor: .theme(
        light: UIColor.white.withAlphaComponent(0.55),
        dark: UIColor.white.withAlphaComponent(0.22)
    ))
    static let onAccent = Color.white
    static let highlightFill = Color(uiColor: .theme(
        light: UIColor.black.withAlphaComponent(0.06),
        dark: UIColor.white.withAlphaComponent(0.12)
    ))
    static let headerPrimary = Color.white
    static let headerMuted = Color.white.opacity(0.82)
    static let headerSecondary = Color.white.opacity(0.7)
    static let headerControlFill = Color.white.opacity(0.22)
    static let headerControlFillDisabled = Color.white.opacity(0.12)
    static let headerIncome = Color(red: 0.62, green: 0.98, blue: 0.78)
    static let headerExpense = Color(red: 1.0, green: 0.78, blue: 0.76)

    static var splashGradient: LinearGradient {
        LinearGradient(
            stops: [
                .init(color: splashTop, location: 0),
                .init(color: splashMid, location: 0.48),
                .init(color: splashBottom, location: 1)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    static var headerFill: some View {
        accent
    }

    static var tripHeaderFill: some View {
        LinearGradient(
            stops: [
                .init(color: tripSplashTop, location: 0),
                .init(color: tripSplashMid, location: 0.46),
                .init(color: tripSplashBottom, location: 1)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    static var headerDecoration: some View {
        Image("header-background")
            .resizable()
            .scaledToFill()
            .environment(\.colorScheme, .dark)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .clipped()
            .blendMode(.screen)
            .opacity(0.8)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    static var tripHeaderDecoration: some View {
        ZStack(alignment: .topTrailing) {
            Image("header-background")
                .resizable()
                .scaledToFill()
                .environment(\.colorScheme, .dark)
                .hueRotation(.degrees(-52))
                .saturation(1.2)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .clipped()
                .blendMode(.screen)
                .opacity(0.62)

            Circle()
                .stroke(Color.white.opacity(0.16), lineWidth: 22)
                .frame(width: 240, height: 240)
                .offset(x: 78, y: -58)

            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color.white.opacity(0.22), Color.white.opacity(0.04), .clear],
                        center: .center,
                        startRadius: 8,
                        endRadius: 110
                    )
                )
                .frame(width: 220, height: 220)
                .offset(x: 86, y: -64)

            AppIcon(.plane, size: 92)
                .foregroundStyle(Color.white.opacity(0.18))
                .rotationEffect(.degrees(-26))
                .offset(x: -22, y: 42)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private extension UIColor {
    static func theme(light: UIColor, dark: UIColor) -> UIColor {
        UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        }
    }
}
