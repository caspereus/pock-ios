//
//  MonthlyRecapDismissal.swift
//  Pock
//

import Foundation
import Observation

/// Remembers which months the user dismissed the recap entry for.
@Observable
final class MonthlyRecapDismissal {
    static let shared = MonthlyRecapDismissal()

    private let key = "pock.recap.dismissedMonths"
    private(set) var dismissedKeys: Set<String>

    private init() {
        let stored = UserDefaults.standard.stringArray(forKey: key) ?? []
        dismissedKeys = Set(stored)
    }

    func isDismissed(_ monthStart: Date, calendar: Calendar) -> Bool {
        dismissedKeys.contains(Self.storageKey(for: monthStart, calendar: calendar))
    }

    func dismiss(_ monthStart: Date, calendar: Calendar) {
        let storageKey = Self.storageKey(for: monthStart, calendar: calendar)
        guard dismissedKeys.insert(storageKey).inserted else { return }
        UserDefaults.standard.set(Array(dismissedKeys).sorted(), forKey: key)
    }

    func reset() {
        dismissedKeys = []
        UserDefaults.standard.removeObject(forKey: key)
    }

    static func storageKey(for monthStart: Date, calendar: Calendar) -> String {
        let year = calendar.component(.year, from: monthStart)
        let month = calendar.component(.month, from: monthStart)
        return String(format: "%04d-%02d", year, month)
    }
}
