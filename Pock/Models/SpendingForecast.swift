//
//  SpendingForecast.swift
//  Pock
//

import Foundation

struct SpendingForecast: Equatable {
    let spent: Double
    let projectedTotal: Double
    let elapsedDays: Int
    let daysInMonth: Int
}

/// Progress toward a usable month-end projection. The Insight card uses this
/// when the run-rate is not ready yet so the empty state can stay useful.
struct SpendingForecastReadiness: Equatable {
    let spent: Double
    let transactionCount: Int
    let activeDays: Int
    let elapsedDays: Int
    let daysInMonth: Int

    static let minimumElapsedDays = 3
    static let minimumTransactions = 3
    static let minimumActiveDays = 2

    var isReady: Bool {
        elapsedDays >= Self.minimumElapsedDays
            && transactionCount >= Self.minimumTransactions
            && activeDays >= Self.minimumActiveDays
            && spent > 0
            && spent.isFinite
    }

    /// Concrete next step while the projection is locked. Prefer the closest gap.
    var unlockHint: String {
        if elapsedDays < Self.minimumElapsedDays {
            return L10n.string("Check back after a few days this month")
        }
        if activeDays < Self.minimumActiveDays {
            return L10n.string("Spend on another day to unlock")
        }
        if transactionCount < Self.minimumTransactions {
            return L10n.string("A couple more spends unlocks projection")
        }
        return L10n.string("More spending history needed")
    }
}

enum SpendingForecastEngine {
    /// Forecast card on the Insight tab (free for all users).
    static let isEnabled = true

    static func spendingToDate(
        transactions: [Transaction],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> [Transaction] {
        guard let month = calendar.dateInterval(of: .month, for: now) else { return [] }
        return transactions.filter {
            $0.countsAsSpending && $0.amount > 0 && $0.amount.isFinite
                && $0.date >= month.start && $0.date <= now
        }
    }

    static func readiness(
        transactions: [Transaction],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> SpendingForecastReadiness? {
        guard let days = calendar.range(of: .day, in: .month, for: now) else {
            return nil
        }

        let spending = spendingToDate(transactions: transactions, now: now, calendar: calendar)
        guard !spending.isEmpty else { return nil }

        let activeDays = Set(spending.map { calendar.startOfDay(for: $0.date) }).count
        let spent = spending.reduce(0) { $0 + $1.amount }

        return SpendingForecastReadiness(
            spent: spent,
            transactionCount: spending.count,
            activeDays: activeDays,
            elapsedDays: calendar.component(.day, from: now),
            daysInMonth: days.count
        )
    }

    /// A calendar-day run rate for the current month. Waiting for activity on
    /// multiple days avoids presenting a single purchase as a reliable pace.
    static func forecast(
        transactions: [Transaction],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> SpendingForecast? {
        guard let readiness = readiness(transactions: transactions, now: now, calendar: calendar),
              readiness.isReady
        else { return nil }

        let projectedTotal = readiness.spent
            * Double(readiness.daysInMonth)
            / Double(readiness.elapsedDays)
        guard projectedTotal.isFinite else { return nil }

        return SpendingForecast(
            spent: readiness.spent,
            projectedTotal: projectedTotal,
            elapsedDays: readiness.elapsedDays,
            daysInMonth: readiness.daysInMonth
        )
    }
}
