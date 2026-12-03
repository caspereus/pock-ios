//
//  SpendingForecastTests.swift
//  PockTests
//

import Foundation
import Testing
@testable import Pock

struct SpendingForecastTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    private func date(_ day: Int, month: Int = 9) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: 12))!
    }

    @Test func projectsOnlyLoggedSpendingInCurrentMonth() {
        let items = [
            Transaction(title: "Food", amount: 10, type: .expense, category: .food, date: date(2)),
            Transaction(title: "Coffee", amount: 20, type: .expense, category: .coffee, date: date(5)),
            Transaction(title: "Utilities", amount: 30, type: .expense, category: .bills, date: date(9)),
            Transaction(title: "Income", amount: 200, type: .income, category: .salary, date: date(7)),
            Transaction(title: "Future", amount: 300, type: .expense, category: .food, date: date(11)),
            Transaction(title: "Previous month", amount: 400, type: .expense, category: .food, date: date(28, month: 8)),
        ]

        let result = SpendingForecastEngine.forecast(transactions: items, now: date(10), calendar: calendar)
        #expect(result?.spent == 60)
        #expect(result?.projectedTotal == 180)
        #expect(result?.elapsedDays == 10)
        #expect(result?.daysInMonth == 30)
    }

    @Test func waitsForSeveralPurchasesAcrossMultipleDays() {
        let first = Transaction(title: "Food", amount: 10, type: .expense, category: .food, date: date(2))
        let second = Transaction(title: "Coffee", amount: 10, type: .expense, category: .coffee, date: date(2))
        let third = Transaction(title: "Transport", amount: 10, type: .expense, category: .transport, date: date(4))

        #expect(SpendingForecastEngine.forecast(transactions: [first, second, third], now: date(2), calendar: calendar) == nil)
        #expect(SpendingForecastEngine.forecast(transactions: [first, second], now: date(5), calendar: calendar) == nil)
        #expect(SpendingForecastEngine.forecast(transactions: [first, second, third], now: date(5), calendar: calendar) != nil)
    }

    @Test func usesActualMonthLengthAtMonthEnd() {
        let items = [2, 14, 28].map {
            Transaction(title: "Expense", amount: 10, type: .expense, category: .food, date: date($0, month: 2))
        }

        let result = SpendingForecastEngine.forecast(transactions: items, now: date(28, month: 2), calendar: calendar)
        #expect(result?.spent == 30)
        #expect(result?.projectedTotal == 30)
    }

    @Test func readinessTracksSpentBeforeProjectionUnlocks() {
        let singleDay = [
            Transaction(title: "Bills", amount: 50_000, type: .expense, category: .bills, date: date(24)),
        ]
        let readiness = SpendingForecastEngine.readiness(
            transactions: singleDay,
            now: date(25),
            calendar: calendar
        )
        #expect(readiness?.spent == 50_000)
        #expect(readiness?.activeDays == 1)
        #expect(readiness?.transactionCount == 1)
        #expect(readiness?.isReady == false)
        #expect(readiness?.unlockHint == L10n.string("Spend on another day to unlock"))
        #expect(SpendingForecastEngine.forecast(transactions: singleDay, now: date(25), calendar: calendar) == nil)
    }

    @Test func readinessAsksForMoreSpendsWhenDaysAreCovered() {
        let items = [
            Transaction(title: "Food", amount: 10, type: .expense, category: .food, date: date(2)),
            Transaction(title: "Coffee", amount: 10, type: .expense, category: .coffee, date: date(4)),
        ]
        let readiness = SpendingForecastEngine.readiness(
            transactions: items,
            now: date(5),
            calendar: calendar
        )
        #expect(readiness?.activeDays == 2)
        #expect(readiness?.transactionCount == 2)
        #expect(readiness?.isReady == false)
        #expect(readiness?.unlockHint == L10n.string("A couple more spends unlocks projection"))
    }
}
