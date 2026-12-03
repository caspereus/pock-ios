//
//  MonthlyBudget.swift
//  Pock
//

import Foundation
import SwiftUI

enum BudgetPeriod: String, Codable, CaseIterable, Identifiable, Hashable {
    case weekly
    case monthly

    var id: String { rawValue }

    var title: String {
        switch self {
        case .weekly: L10n.string("Weekly")
        case .monthly: L10n.string("Monthly")
        }
    }

    var limitLabel: String {
        switch self {
        case .weekly: L10n.string("Weekly limit")
        case .monthly: L10n.string("Monthly limit")
        }
    }

    var calendarComponent: Calendar.Component {
        switch self {
        case .weekly: .weekOfYear
        case .monthly: .month
        }
    }

    func interval(containing date: Date, calendar: Calendar = .current) -> DateInterval {
        calendar.dateInterval(of: calendarComponent, for: date)
            ?? DateInterval(start: calendar.startOfDay(for: date), duration: 86_400)
    }

    var thisPeriodTitle: String {
        switch self {
        case .weekly: L10n.string("This week")
        case .monthly: L10n.string("This month")
        }
    }

    var remainingTitle: String {
        switch self {
        case .weekly: L10n.string("Left this week")
        case .monthly: L10n.string("Left this month")
        }
    }

    func pace(around date: Date, calendar: Calendar = .current) -> BudgetPace {
        BudgetPace(period: self, around: date, calendar: calendar)
    }

    func emptyExpensesTitle(categoryName: String) -> String {
        switch self {
        case .weekly: L10n.string("No \(categoryName) expenses this week.")
        case .monthly: L10n.string("No \(categoryName) expenses this month.")
        }
    }
}

/// Days elapsed / remaining in a budget envelope, plus daily safe-to-spend.
struct BudgetPace: Equatable {
    let daysInPeriod: Int
    let dayIndex: Int
    let daysLeft: Int

    init(period: BudgetPeriod, around date: Date, calendar: Calendar = .current) {
        let interval = period.interval(containing: date, calendar: calendar)
        let start = calendar.startOfDay(for: interval.start)
        let end = calendar.startOfDay(for: interval.end)
        let days = max(calendar.dateComponents([.day], from: start, to: end).day ?? 1, 1)
        let index = max(
            (calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: date)).day ?? 0) + 1,
            1
        )
        daysInPeriod = days
        dayIndex = min(index, days)
        daysLeft = max(days - dayIndex + 1, 1)
    }

    var expectedProgress: Double {
        Double(dayIndex) / Double(daysInPeriod)
    }

    /// `floor(remaining / daysLeft including today)`. Zero when the envelope is spent.
    func dailySafe(remaining: Double) -> Double {
        guard remaining > 0 else { return 0 }
        return (remaining / Double(daysLeft)).rounded(.down)
    }
}

/// Per-category spending cap. Legacy backups may encode as a bare `Double` (monthly).
struct CategoryBudget: Codable, Equatable, Hashable {
    var amount: Double
    var period: BudgetPeriod

    init(amount: Double, period: BudgetPeriod = .monthly) {
        self.amount = amount
        self.period = period
    }

    init(from decoder: Decoder) throws {
        if let container = try? decoder.container(keyedBy: CodingKeys.self),
           container.contains(.amount) {
            amount = try container.decode(Double.self, forKey: .amount)
            period = try container.decodeIfPresent(BudgetPeriod.self, forKey: .period) ?? .monthly
            return
        }

        let single = try decoder.singleValueContainer()
        amount = try single.decode(Double.self)
        period = .monthly
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(amount, forKey: .amount)
        try container.encode(period, forKey: .period)
    }

    private enum CodingKeys: String, CodingKey {
        case amount
        case period
    }
}

struct BudgetEnvelope: Identifiable, Equatable {
    var category: SpendCategory
    var limit: Double
    var spent: Double
    var period: BudgetPeriod

    var id: SpendCategory { category }

    var remaining: Double { limit - spent }

    var progress: Double {
        guard limit > 0 else { return spent > 0 ? 1 : 0 }
        return spent / limit
    }

    var isOver: Bool { spent > limit }
    var isNearLimit: Bool { !isOver && progress >= 0.8 }

    var tintColor: Color {
        if isOver { AppTheme.expense }
        else if isNearLimit { AppTheme.caution }
        else { category.color }
    }

    var visualProgress: Double {
        min(max(progress, 0), 1)
    }
}
