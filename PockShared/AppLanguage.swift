//
//  AppLanguage.swift
//  Pock
//

import Foundation

enum AppLanguage: String, CaseIterable, Identifiable, Codable {
    case system
    case english = "en"
    case indonesian = "id"

    var id: String { rawValue }

    static let storageKey = "pock.language"

    var title: String {
        switch self {
        case .system: L10n.string("System")
        case .english: "English"
        case .indonesian: "Bahasa Indonesia"
        }
    }

    var detail: String {
        switch self {
        case .system: L10n.string("Match the iPhone language")
        case .english: L10n.string("Use English throughout Pock")
        case .indonesian: L10n.string("Use Indonesian throughout Pock")
        }
    }

    var resolvedLocale: Locale {
        switch self {
        case .system:
            let preferred = Locale.preferredLanguages.first ?? "en"
            if preferred.lowercased().hasPrefix("id") {
                return Locale(identifier: "id")
            }
            return Locale(identifier: "en")
        case .english:
            return Locale(identifier: "en")
        case .indonesian:
            return Locale(identifier: "id")
        }
    }

    var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = resolvedLocale
        return calendar
    }

    static var stored: AppLanguage {
        let raw = AppGroup.defaults.string(forKey: storageKey)
            ?? UserDefaults.standard.string(forKey: storageKey)
        return raw.flatMap(AppLanguage.init(rawValue:)) ?? .system
    }

    static var resolvedLocale: Locale { stored.resolvedLocale }

    func persist() {
        AppGroup.defaults.set(rawValue, forKey: Self.storageKey)
        UserDefaults.standard.set(rawValue, forKey: Self.storageKey)
    }
}

enum L10n {
    static func string(_ key: String.LocalizationValue) -> String {
        string(key, locale: AppLanguage.resolvedLocale)
    }

    static func string(
        _ key: String.LocalizationValue,
        locale: Locale
    ) -> String {
        String(localized: key, locale: locale)
    }
}

extension Date {
    func localizedFormatted(_ style: Date.FormatStyle) -> String {
        formatted(style.locale(AppLanguage.resolvedLocale))
    }
}
