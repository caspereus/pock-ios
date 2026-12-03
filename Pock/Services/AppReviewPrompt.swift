//
//  AppReviewPrompt.swift
//  Pock
//

import StoreKit
import UIKit

@MainActor
enum AppReviewPrompt {
    private static let createsKey = "pock.review.successfulCreates"
    private static let promptedKey = "pock.review.didPrompt"
    private static let threshold = 3

    private static var pendingPrompt = false

    /// Counts a successful new expense or income. Requests a rating after 3.
    static func recordSuccessfulCreates(_ count: Int = 1, demoMode: Bool) {
        guard !demoMode, count > 0 else { return }
        guard !UserDefaults.standard.bool(forKey: promptedKey) else { return }

        let total = UserDefaults.standard.integer(forKey: createsKey) + count
        UserDefaults.standard.set(total, forKey: createsKey)

        if total >= threshold {
            pendingPrompt = true
        }
    }

    /// Call after a save flow dismisses so the system prompt is not covered.
    static func presentIfPending() {
        guard pendingPrompt else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(400))
            guard pendingPrompt else { return }
            pendingPrompt = false
            guard !UserDefaults.standard.bool(forKey: promptedKey) else { return }

            UserDefaults.standard.set(true, forKey: promptedKey)

            guard let scene = windowScene else { return }
            AppStore.requestReview(in: scene)
        }
    }

    static func resetForFirstLaunch() {
        pendingPrompt = false
        UserDefaults.standard.removeObject(forKey: createsKey)
        UserDefaults.standard.removeObject(forKey: promptedKey)
    }

    private static var windowScene: UIWindowScene? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
    }
}
