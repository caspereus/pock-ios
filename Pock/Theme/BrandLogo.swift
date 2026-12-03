//
//  BrandLogo.swift
//  Pock
//

import SwiftUI

struct BrandLogo: View {
    enum Style {
        case splash
        case lock
        case home
        case share
    }

    var style: Style = .home
    var color: Color? = nil

    var body: some View {
        Image("BrandLogo")
            .resizable()
            .renderingMode(.template)
            .scaledToFit()
            .frame(height: height)
            .foregroundStyle(resolvedColor)
            .accessibilityLabel(Brand.displayName)
    }

    private var height: CGFloat {
        switch style {
        case .splash: 64
        case .lock: 28
        case .home: AppLayout.rowIcon
        case .share: 52
        }
    }

    private var resolvedColor: Color {
        if let color { return color }
        switch style {
        case .lock: return AppTheme.textPrimary
        case .splash, .home, .share: return Color.white
        }
    }
}

enum Brand {
    static let name = "Pock"
    static let displayName = "pock"
    static let appStoreURL = URL(string: "https://apps.apple.com/app/id6813095587")!

    /// Message + App Store link for the system share sheet.
    static var recommendShareText: String {
        """
        \(L10n.string("I've been using Pock to track spending — private, on your iPhone."))
        \(appStoreURL.absoluteString)
        """
    }
}

struct BrandPlusMark: View {
    var color: Color = .white
    var size: CGFloat = 14

    var body: some View {
        BrandPlusGlyph()
            .fill(color)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

struct BrandPlusGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        let thickness = min(rect.width, rect.height) * 0.30
        let radius = thickness / 2
        var path = Path()
        path.addRoundedRect(
            in: CGRect(
                x: 0,
                y: (rect.height - thickness) / 2,
                width: rect.width,
                height: thickness
            ),
            cornerSize: CGSize(width: radius, height: radius)
        )
        path.addRoundedRect(
            in: CGRect(
                x: (rect.width - thickness) / 2,
                y: 0,
                width: thickness,
                height: rect.height
            ),
            cornerSize: CGSize(width: radius, height: radius)
        )
        return path
    }
}

#Preview("Splash") {
    BrandLogo(style: .splash)
        .padding()
        .background(AppTheme.splashMid)
}

#Preview("Home") {
    BrandLogo(style: .home)
        .padding()
        .background(AppTheme.splashMid)
}

#Preview("Lock") {
    BrandLogo(style: .lock)
        .padding()
        .background(AppTheme.background)
}
