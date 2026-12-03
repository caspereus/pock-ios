//
//  AppAppearance.swift
//  Pock
//

import SwiftUI
import UIKit

enum AppAppearance: String, Codable, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: L10n.string("System")
        case .light: L10n.string("Light")
        case .dark: L10n.string("Dark")
        }
    }

    var imageName: String {
        switch self {
        case .system: "settings-appearance-system"
        case .light: "settings-appearance-light"
        case .dark: "settings-appearance-dark"
        }
    }

    var preferredColorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }

    var userInterfaceStyle: UIUserInterfaceStyle {
        switch self {
        case .system: .unspecified
        case .light: .light
        case .dark: .dark
        }
    }
}

extension View {
    func followsAppAppearance(_ appearance: AppAppearance) -> some View {
        preferredColorScheme(appearance.preferredColorScheme)
            .background {
                ColorSchemeWindowSync(appearance: appearance)
            }
    }

    func followsAppLanguage(_ language: AppLanguage) -> some View {
        environment(\.locale, language.resolvedLocale)
            .environment(\.calendar, language.calendar)
    }
}

/// Sheets keep a stale `overrideUserInterfaceStyle` from presentation time,
/// so theme changes in Settings would not update this sheet until it was dismissed.
private struct ColorSchemeWindowSync: UIViewRepresentable {
    var appearance: AppAppearance

    func makeUIView(context: Context) -> ColorSchemeSyncView {
        let view = ColorSchemeSyncView()
        view.appearance = appearance
        return view
    }

    func updateUIView(_ uiView: ColorSchemeSyncView, context: Context) {
        uiView.appearance = appearance
        uiView.apply()
    }
}

private final class ColorSchemeSyncView: UIView {
    var appearance: AppAppearance = .system

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        isAccessibilityElement = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        apply()
    }

    func apply() {
        let style = appearance.userInterfaceStyle
        window?.overrideUserInterfaceStyle = style

        guard var controller = nearestViewController else { return }
        while let parent = controller.parent {
            controller = parent
        }
        apply(style, to: controller)
    }

    private func apply(_ style: UIUserInterfaceStyle, to controller: UIViewController) {
        controller.overrideUserInterfaceStyle = style
        for child in controller.children {
            apply(style, to: child)
        }
        if let presented = controller.presentedViewController {
            apply(style, to: presented)
        }
    }

    private var nearestViewController: UIViewController? {
        var responder: UIResponder? = next
        while let current = responder {
            if let controller = current as? UIViewController {
                return controller
            }
            responder = current.next
        }
        return nil
    }
}
