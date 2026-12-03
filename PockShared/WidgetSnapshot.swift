//
//  WidgetSnapshot.swift
//  Pock
//

import Foundation

enum WidgetKind {
    static let balance = "com.pock.widget.balance"
    static let trip = "com.pock.widget.trip"
    static let budget = "com.pock.widget.budget"
    static let budgets = "com.pock.widget.budgets"
    static let month = "com.pock.widget.month"
    static let addControl = "com.pock.control.add"
    static let scanControl = "com.pock.control.scan"
}

enum PockOpenDestination: String, Sendable {
    case add
    case scan
}

enum PockPendingOpen {
    static let didQueue = Notification.Name("pock.pendingOpen")

    private static let key = "pock.pendingOpen"

    static func queue(_ destination: PockOpenDestination) {
        AppGroup.defaults.set(destination.rawValue, forKey: key)
        NotificationCenter.default.post(name: didQueue, object: destination.rawValue)
    }

    static func consume() -> PockOpenDestination? {
        guard let raw = AppGroup.defaults.string(forKey: key) else { return nil }
        AppGroup.defaults.removeObject(forKey: key)
        return PockOpenDestination(rawValue: raw)
    }
}

enum PockURL {
    static let scheme = "pock"
    static let home = URL(string: "pock://home")!
    static let add = URL(string: "pock://add")!
    static let scan = URL(string: "pock://scan")!
    static let notifications = URL(string: "pock://notifications")!
    static let trips = URL(string: "pock://trip")!
    static let budget = URL(string: "pock://budget")!

    static func isAdd(_ url: URL) -> Bool {
        url.scheme == scheme && url.host == "add"
    }

    static func isScan(_ url: URL) -> Bool {
        url.scheme == scheme && url.host == "scan"
    }

    static func isNotifications(_ url: URL) -> Bool {
        url.scheme == scheme && url.host == "notifications"
    }

    static func isBudget(_ url: URL) -> Bool {
        url.scheme == scheme && url.host == "budget"
    }

    static func goal(_ id: UUID) -> URL {
        URL(string: "pock://goal/\(id.uuidString)")!
    }

    static func isGoal(_ url: URL) -> UUID? {
        guard url.scheme == scheme, url.host == "goal" else { return nil }
        let value = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        return UUID(uuidString: value)
    }

    static func trip(_ id: UUID) -> URL {
        URL(string: "pock://trip/\(id.uuidString)")!
    }

    static func tripID(from url: URL) -> UUID? {
        guard url.scheme == scheme, url.host == "trip" else { return nil }
        let value = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard !value.isEmpty else { return nil }
        return UUID(uuidString: value)
    }

    static func isTrips(_ url: URL) -> Bool {
        url.scheme == scheme && url.host == "trip"
    }
}

enum AppGroup {
    static let suiteName = "group.com.pock"
    static let snapshotKey = "pock.widget.snapshot"

    static var defaults: UserDefaults {
        UserDefaults(suiteName: suiteName) ?? .standard
    }
}

struct WidgetTransaction: Codable, Equatable, Identifiable, Sendable {
    var id: UUID
    var title: String
    var amount: Double
    var isIncome: Bool
    var categoryTitle: String
    var categoryRed: Double
    var categoryGreen: Double
    var categoryBlue: Double
    var date: Date
}

struct WidgetMonthDay: Codable, Equatable, Sendable {
    var day: Int
    var hasSpending: Bool
    var hasIncome: Bool
}

struct WidgetBudget: Codable, Equatable, Identifiable, Sendable {
    var categoryRaw: String
    var categoryTitle: String
    var categoryRed: Double
    var categoryGreen: Double
    var categoryBlue: Double
    var limit: Double
    var spent: Double

    var id: String { categoryRaw }

    var remaining: Double { limit - spent }

    var progress: Double {
        guard limit > 0 else { return spent > 0 ? 1 : 0 }
        return spent / limit
    }

    var visualProgress: Double {
        min(max(progress, 0), 1)
    }

    var percent: Int {
        guard limit > 0 else { return 0 }
        return Int(((spent / limit) * 100).rounded())
    }

    var isOver: Bool { spent > limit }

    var isNear: Bool { !isOver && progress >= 0.8 }
}

struct WidgetTrip: Codable, Equatable, Identifiable, Sendable {
    var id: UUID
    var name: String
    var isOn: Bool
    var startDate: Date
    var endDate: Date?
    var expense: Double
    var income: Double
    var recordCount: Int

    func dateLabel(calendar: Calendar = AppLanguage.stored.calendar) -> String {
        let start = formatted(startDate, calendar: calendar)
        guard let endDate else { return start }
        if calendar.isDate(startDate, inSameDayAs: endDate) {
            return start
        }
        return "\(start) – \(formatted(endDate, calendar: calendar))"
    }

    func progressLine(calendar: Calendar = AppLanguage.stored.calendar, now: Date = .now) -> String {
        let today = calendar.startOfDay(for: now)
        if let endDate {
            let end = calendar.startOfDay(for: endDate)
            let remaining = calendar.dateComponents([.day], from: today, to: end).day ?? 0
            if remaining > 1 { return L10n.string("\(remaining) days left") }
            if remaining == 1 { return L10n.string("1 day left") }
            if remaining == 0 { return L10n.string("Last day") }
            return dateLabel(calendar: calendar)
        }
        let start = calendar.startOfDay(for: startDate)
        let day = max((calendar.dateComponents([.day], from: start, to: today).day ?? 0) + 1, 1)
        return L10n.string("Day \(day)")
    }

    var recordsLine: String {
        recordCount == 1
            ? L10n.string("1 record")
            : L10n.string("\(recordCount) records")
    }

    var destination: URL { PockURL.trip(id) }

    private func formatted(_ date: Date, calendar: Calendar) -> String {
        if calendar.isDate(date, equalTo: .now, toGranularity: .year) {
            return date.localizedFormatted(.dateTime.day().month(.abbreviated))
        }
        return date.localizedFormatted(.dateTime.day().month(.abbreviated).year())
    }
}

struct WidgetSnapshot: Codable, Equatable, Sendable {
    var currencyCode: String
    var monthStart: Date
    var monthBalance: Double
    var monthIncome: Double
    var monthExpense: Double
    var budgetLimit: Double
    var budgetSpent: Double
    var recent: [WidgetTransaction]
    var updatedAt: Date
    var trip: WidgetTrip? = nil
    var budgets: [WidgetBudget] = []
    var monthDays: [WidgetMonthDay]? = nil

    var focusBudget: WidgetBudget? { budgets.first }

    var hasBudget: Bool { budgetLimit > 0 || !budgets.isEmpty }

    var budgetRemaining: Double { budgetLimit - budgetSpent }

    var budgetProgress: Double {
        guard budgetLimit > 0 else { return 0 }
        return min(max(budgetSpent / budgetLimit, 0), 1)
    }

    var budgetPercent: Int {
        guard budgetLimit > 0 else { return 0 }
        return Int(((budgetSpent / budgetLimit) * 100).rounded())
    }

    var isOverBudget: Bool { hasBudget && budgetSpent > budgetLimit }

    var isNearBudget: Bool { hasBudget && !isOverBudget && budgetProgress >= 0.8 }

    /// Income is strictly greater than expense for the month.
    var isIncomeAhead: Bool { monthIncome > monthExpense }

    /// Expense is strictly greater than income for the month.
    var isExpenseAhead: Bool { monthExpense > monthIncome }

    func monthDayCount(calendar: Calendar = AppLanguage.stored.calendar) -> Int {
        calendar.range(of: .day, in: .month, for: monthStart)?.count ?? 30
    }

    func monthElapsedDays(
        calendar: Calendar = AppLanguage.stored.calendar,
        now: Date = .now
    ) -> Int {
        let days = monthDayCount(calendar: calendar)
        guard calendar.isDate(now, equalTo: monthStart, toGranularity: .month) else {
            // Snapshot from another month: treat as complete if past, empty if future.
            if now < monthStart { return 0 }
            return days
        }
        let day = calendar.component(.day, from: now)
        return min(max(day, 1), days)
    }

    func monthProgressPercent(
        calendar: Calendar = AppLanguage.stored.calendar,
        now: Date = .now
    ) -> Int {
        let days = monthDayCount(calendar: calendar)
        guard days > 0 else { return 0 }
        return Int((Double(monthElapsedDays(calendar: calendar, now: now)) / Double(days) * 100).rounded())
    }

    /// Leading blank cells before day 1 so the grid aligns to the week start.
    func monthLeadingBlanks(calendar: Calendar = AppLanguage.stored.calendar) -> Int {
        let weekday = calendar.component(.weekday, from: monthStart)
        return (weekday - calendar.firstWeekday + 7) % 7
    }

    static var empty: WidgetSnapshot {
        WidgetSnapshot(
            currencyCode: "IDR",
            monthStart: Calendar.current.dateInterval(of: .month, for: .now)?.start ?? .now,
            monthBalance: 0,
            monthIncome: 0,
            monthExpense: 0,
            budgetLimit: 0,
            budgetSpent: 0,
            recent: [],
            updatedAt: .now,
            trip: nil,
            budgets: []
        )
    }

    static var preview: WidgetSnapshot {
        let calendar = Calendar.current
        let monthStart = calendar.dateInterval(of: .month, for: .now)?.start ?? .now
        return WidgetSnapshot(
            currencyCode: "IDR",
            monthStart: monthStart,
            monthBalance: 2_180_000,
            monthIncome: 10_000_000,
            monthExpense: 7_820_000,
            budgetLimit: 8_350_000,
            budgetSpent: 4_120_000,
            recent: [
                WidgetTransaction(
                    id: UUID(),
                    title: "Kopi Kenangan",
                    amount: 24_000,
                    isIncome: false,
                    categoryTitle: "Coffee",
                    categoryRed: 0.62,
                    categoryGreen: 0.38,
                    categoryBlue: 0.22,
                    date: .now
                ),
                WidgetTransaction(
                    id: UUID(),
                    title: "Beli beras 5kg",
                    amount: 78_000,
                    isIncome: false,
                    categoryTitle: "Food",
                    categoryRed: 0.95,
                    categoryGreen: 0.55,
                    categoryBlue: 0.20,
                    date: calendar.date(byAdding: .day, value: -1, to: .now) ?? .now
                ),
                WidgetTransaction(
                    id: UUID(),
                    title: "Gaji bulanan",
                    amount: 10_000_000,
                    isIncome: true,
                    categoryTitle: "Salary",
                    categoryRed: 0.15,
                    categoryGreen: 0.62,
                    categoryBlue: 0.42,
                    date: calendar.date(byAdding: .day, value: -2, to: .now) ?? .now
                ),
            ],
            updatedAt: .now,
            trip: WidgetTrip(
                id: UUID(uuidString: "A1B2C3D4-E5F6-7890-ABCD-EF1234567890") ?? UUID(),
                name: "Bali",
                isOn: true,
                startDate: calendar.date(byAdding: .day, value: -3, to: .now) ?? .now,
                endDate: calendar.date(byAdding: .day, value: 2, to: .now),
                expense: 4_850_000,
                income: 0,
                recordCount: 12
            ),
            budgets: [
                WidgetBudget(
                    categoryRaw: "food",
                    categoryTitle: "Food",
                    categoryRed: 0.95,
                    categoryGreen: 0.55,
                    categoryBlue: 0.20,
                    limit: 2_500_000,
                    spent: 2_180_000
                ),
                WidgetBudget(
                    categoryRaw: "coffee",
                    categoryTitle: "Coffee",
                    categoryRed: 0.62,
                    categoryGreen: 0.38,
                    categoryBlue: 0.22,
                    limit: 600_000,
                    spent: 420_000
                ),
                WidgetBudget(
                    categoryRaw: "transport",
                    categoryTitle: "Transport",
                    categoryRed: 0.25,
                    categoryGreen: 0.50,
                    categoryBlue: 0.90,
                    limit: 1_200_000,
                    spent: 380_000
                ),
            ]
        )
    }

    static var tripPreview: WidgetSnapshot { preview }
}

enum WidgetSnapshotStore {
    static func save(_ snapshot: WidgetSnapshot) {
        do {
            let data = try JSONEncoder().encode(snapshot)
            AppGroup.defaults.set(data, forKey: AppGroup.snapshotKey)
        } catch {
            // Keep the last successful snapshot if encoding fails.
        }
    }

    static func load() -> WidgetSnapshot? {
        guard let data = AppGroup.defaults.data(forKey: AppGroup.snapshotKey) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }
}

enum WidgetCurrency {
    static func format(
        _ amount: Double,
        currencyCode: String,
        signed: Bool = false,
        compact: Bool = false
    ) -> String {
        let value = compact ? compactString(amount, currencyCode: currencyCode) : fullString(abs(amount), currencyCode: currencyCode)
        if signed {
            if amount > 0 { return "+\(value)" }
            if amount < 0 { return compact ? compactString(amount, currencyCode: currencyCode) : "-\(value)" }
        }
        return compact ? compactString(amount, currencyCode: currencyCode) : value
    }

    private static func fullString(_ amount: Double, currencyCode: String) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currencyCode
        if currencyCode == "IDR" {
            formatter.locale = Locale(identifier: "id_ID")
            formatter.maximumFractionDigits = 0
            formatter.minimumFractionDigits = 0
        } else {
            formatter.maximumFractionDigits = 2
        }
        return formatter.string(from: NSNumber(value: amount)) ?? "\(amount)"
    }

    private static func compactString(_ amount: Double, currencyCode: String) -> String {
        let sign = amount < 0 ? "-" : ""
        let absAmount = abs(amount)
        let prefix = "\(sign)\(symbol(for: currencyCode))"

        func trimmed(_ value: Double) -> String {
            let formatter = NumberFormatter()
            formatter.locale = Locale(identifier: currencyCode == "IDR" ? "id_ID" : "en_US_POSIX")
            formatter.maximumFractionDigits = value >= 10 ? 0 : 1
            formatter.minimumFractionDigits = 0
            formatter.numberStyle = .decimal
            return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
        }

        if currencyCode == "IDR" {
            if absAmount >= 1_000_000_000 {
                return "\(prefix)\(trimmed(absAmount / 1_000_000_000))\u{00A0}M"
            }
            if absAmount >= 1_000_000 {
                return "\(prefix)\(trimmed(absAmount / 1_000_000))\u{00A0}jt"
            }
            if absAmount >= 10_000 {
                return "\(prefix)\(trimmed(absAmount / 1_000))\u{00A0}rb"
            }
        } else if absAmount >= 1_000_000 {
            return "\(prefix)\(trimmed(absAmount / 1_000_000))M"
        } else if absAmount >= 1_000 {
            return "\(prefix)\(trimmed(absAmount / 1_000))K"
        }

        return "\(sign)\(fullString(absAmount, currencyCode: currencyCode))"
    }

    private static func symbol(for currencyCode: String) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currencyCode
        if currencyCode == "IDR" {
            formatter.locale = Locale(identifier: "id_ID")
        }
        return formatter.currencySymbol ?? currencyCode
    }
}
