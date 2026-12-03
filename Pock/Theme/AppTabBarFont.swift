//
//  AppTabBarFont.swift
//  Pock
//

import UIKit

enum AppTabBarFont {
    static func apply(_ choice: AppFontChoice) {
        let font: UIFont
        switch choice {
        case .system:
            font = .systemFont(ofSize: 10, weight: .regular)
        }

        let attributes: [NSAttributedString.Key: Any] = [.font: font]
        UITabBarItem.appearance().setTitleTextAttributes(attributes, for: .normal)
        UITabBarItem.appearance().setTitleTextAttributes(attributes, for: .selected)

        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                apply(attributes, in: window)
            }
        }
    }

    private static func apply(
        _ attributes: [NSAttributedString.Key: Any],
        in view: UIView
    ) {
        if let tabBar = view as? UITabBar {
            for item in tabBar.items ?? [] {
                item.setTitleTextAttributes(attributes, for: .normal)
                item.setTitleTextAttributes(attributes, for: .selected)
            }
        }
        for subview in view.subviews {
            apply(attributes, in: subview)
        }
    }
}
