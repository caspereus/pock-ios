//
//  AppFontChoice.swift
//  Pock
//

import Foundation
import Observation

enum AppFontChoice: String, Codable, CaseIterable, Identifiable {
    case system

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: L10n.string("SF Pro")
        }
    }

    var detail: String {
        switch self {
        case .system: L10n.string("Apple's system font")
        }
    }

    var imageName: String {
        switch self {
        case .system: "settings-font-system"
        }
    }
}

@Observable
final class AppTypography {
    static let shared = AppTypography()

    var choice: AppFontChoice = .system

    func apply(_ choice: AppFontChoice) {
        self.choice = choice
    }
}
