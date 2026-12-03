//
//  GoalShareService.swift
//  Pock
//

import SwiftUI
import UIKit

enum GoalShareDestination: String, CaseIterable, Identifiable {
    case instagramStories
    case whatsApp
    case more

    var id: String { rawValue }

    var title: String {
        switch self {
        case .instagramStories: "Instagram Stories"
        case .whatsApp: "WhatsApp"
        case .more: "More"
        }
    }

    var subtitle: String {
        switch self {
        case .instagramStories: "Post a full story frame"
        case .whatsApp: "Send a message"
        case .more: "Save or share elsewhere"
        }
    }

    var icon: AppIconName {
        switch self {
        case .instagramStories: .camera
        case .whatsApp: .message
        case .more: .dotsCircle
        }
    }

    var tint: Color {
        switch self {
        case .instagramStories: Color(red: 0.90, green: 0.25, blue: 0.55)
        case .whatsApp: Color(red: 0.15, green: 0.70, blue: 0.38)
        case .more: AppTheme.accent
        }
    }
}

@MainActor
enum GoalShareService {
    private static let instagramStoriesURL = URL(string: "instagram-stories://share")!
    private static let whatsAppURL = URL(string: "whatsapp://app")!

    static var canOpenInstagramStories: Bool {
        UIApplication.shared.canOpenURL(instagramStoriesURL)
    }

    static var canOpenWhatsApp: Bool {
        UIApplication.shared.canOpenURL(whatsAppURL)
    }

    static func render<Content: View>(_ content: Content, size: CGSize) -> UIImage? {
        let renderer = ImageRenderer(
            content: content.environment(\.colorScheme, .dark)
        )
        renderer.proposedSize = ProposedViewSize(size)
        renderer.scale = 1
        renderer.isOpaque = true
        return renderer.uiImage
    }

    static func shareToInstagramStories(
        image: UIImage,
        top: Color = AppTheme.splashTop,
        bottom: Color = AppTheme.splashBottom
    ) -> Bool {
        guard canOpenInstagramStories, let png = image.pngData() else { return false }

        let items: [String: Any] = [
            "com.instagram.sharedSticker.backgroundImage": png,
            "com.instagram.sharedSticker.backgroundTopColor": hex(top),
            "com.instagram.sharedSticker.backgroundBottomColor": hex(bottom)
        ]

        UIPasteboard.general.setItems(
            [items],
            options: [.expirationDate: Date().addingTimeInterval(60 * 5)]
        )

        var components = URLComponents(url: instagramStoriesURL, resolvingAgainstBaseURL: false)
        components?.queryItems = [
            URLQueryItem(name: "source_application", value: Bundle.main.bundleIdentifier ?? "com.pock")
        ]
        guard let url = components?.url else { return false }
        UIApplication.shared.open(url)
        return true
    }

    static func shareToWhatsApp(message: String) -> Bool {
        guard canOpenWhatsApp else { return false }
        var components = URLComponents(string: "whatsapp://send")
        components?.queryItems = [URLQueryItem(name: "text", value: message)]
        guard let url = components?.url else { return false }
        UIApplication.shared.open(url)
        return true
    }

    static func presentSystemShare(image: UIImage, message: String, from viewController: UIViewController? = nil) {
        let items: [Any] = [message, image]
        let activity = UIActivityViewController(activityItems: items, applicationActivities: nil)

        let presenter = viewController
            ?? UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first { $0.isKeyWindow }?
            .rootViewController?
            .topMost

        if let popover = activity.popoverPresentationController, let presenter {
            popover.sourceView = presenter.view
            popover.sourceRect = CGRect(
                x: presenter.view.bounds.midX,
                y: presenter.view.bounds.maxY - 20,
                width: 1,
                height: 1
            )
            popover.permittedArrowDirections = []
        }

        presenter?.present(activity, animated: true)
    }

    private static func hex(_ color: Color) -> String {
        let ui = UIColor(color)
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(
            format: "#%02X%02X%02X",
            Int((r * 255).rounded()),
            Int((g * 255).rounded()),
            Int((b * 255).rounded())
        )
    }
}

private extension UIViewController {
    var topMost: UIViewController {
        if let presented = presentedViewController {
            return presented.topMost
        }
        if let nav = self as? UINavigationController, let visible = nav.visibleViewController {
            return visible.topMost
        }
        if let tab = self as? UITabBarController, let selected = tab.selectedViewController {
            return selected.topMost
        }
        return self
    }
}
