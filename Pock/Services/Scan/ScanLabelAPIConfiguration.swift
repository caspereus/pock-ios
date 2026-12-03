//
//  ScanLabelAPIConfiguration.swift
//  Pock
//

import Foundation

/// Info.plist / UserDefaults gates for the opt-in cloud scan label helper.
enum ScanLabelAPIConfiguration {
    static let userEnabledKey = "pock.scan.cloudAssist"
    private static let deviceIdKey = "pock.scan.deviceId"

    static var baseURL: URL? {
#if DEBUG
        if let override = UserDefaults.standard.string(forKey: "pock.scan.apiBaseURLOverride"),
           let url = URL(string: override), !override.isEmpty {
            return url
        }
#endif
        guard let raw = Bundle.main.object(forInfoDictionaryKey: "PockScanLabelAPIBaseURL") as? String
        else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return URL(string: trimmed)
    }

    static var bearerToken: String? {
#if DEBUG
        if let override = UserDefaults.standard.string(forKey: "pock.scan.apiSecretOverride"),
           !override.isEmpty {
            return override
        }
#endif
        guard let raw = Bundle.main.object(forInfoDictionaryKey: "PockScanLabelAPISecret") as? String
        else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    static var isConfigured: Bool {
        baseURL != nil && bearerToken != nil
    }

    static var isUserEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: userEnabledKey) }
        set { UserDefaults.standard.set(newValue, forKey: userEnabledKey) }
    }

    /// Stable install id for rate limiting (`X-Device-Id`).
    static var deviceId: String {
        if let existing = UserDefaults.standard.string(forKey: deviceIdKey),
           existing.count >= 8, existing.count <= 128 {
            return existing
        }
        let generated = UUID().uuidString
        UserDefaults.standard.set(generated, forKey: deviceIdKey)
        return generated
    }

    static func isActive(isPlus: Bool) -> Bool {
        isConfigured && isUserEnabled && isPlus
    }
}

/// Passed through `ScanContext` so the parser stays free of UI / StoreKit.
struct ScanCloudAssist: Equatable, Sendable {
    var isPlus: Bool
    var userEnabled: Bool
    /// Tests force this; production leaves `nil` to read Info.plist / DEBUG overrides.
    var configurationOverride: Bool? = nil

    var isActive: Bool {
        let configured = configurationOverride ?? ScanLabelAPIConfiguration.isConfigured
        return configured && isPlus && userEnabled
    }

    static let disabled = ScanCloudAssist(isPlus: false, userEnabled: false)
}
