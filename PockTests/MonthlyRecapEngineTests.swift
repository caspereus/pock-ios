//
//  MonthlyRecapEngineTests.swift
//  PockTests
//

import Foundation
import Testing
@testable import Pock

struct MonthlyRecapEngineTests {
    @Test func recapAppearsAtMinimumTransactionCount() {
        let transactions = (0..<MonthlyRecapEngine.minimumSpendingCount).map { index in
            Transaction(
                title: "Expense \(index)",
                amount: 10_000,
                type: .expense,
                category: .food
            )
        }

        #expect(MonthlyRecapEngine.meetsMinimumTransactionThreshold(transactions))
    }

    @Test func recapStaysHiddenBelowMinimumTransactionCount() {
        let transactions = (0..<(MonthlyRecapEngine.minimumSpendingCount - 1)).map { index in
            Transaction(
                title: "Expense \(index)",
                amount: 10_000,
                type: .expense,
                category: .food
            )
        }

        #expect(!MonthlyRecapEngine.meetsMinimumTransactionThreshold(transactions))
    }

    @Test func thresholdCountsExpensesButIgnoresIncome() {
        let transactions = [
            Transaction(title: "Expense 1", amount: 10_000, type: .expense, category: .food),
            Transaction(title: "Expense 2", amount: 10_000, type: .expense, category: .food),
            Transaction(title: "Income", amount: 100_000, type: .income, category: .salary),
        ]

        #expect(!MonthlyRecapEngine.meetsMinimumTransactionThreshold(transactions))

        var withThirdExpense = transactions
        withThirdExpense.append(
            Transaction(title: "Utilities", amount: 20_000, type: .expense, category: .bills)
        )
        #expect(MonthlyRecapEngine.meetsMinimumTransactionThreshold(withThirdExpense))
    }

    @Test func firstTrackedMonthIgnoresNonSpendingHistory() {
        let monthStart = ScanTestSupport.now
        let previousDate = monthStart.addingTimeInterval(-86_400)
        let history = [
            Transaction(title: "Income", amount: 100_000, type: .income, category: .salary, date: previousDate),
        ]

        #expect(MonthlyRecapEngine.isFirstTrackedMonth(transactions: history, before: monthStart))

        let withSpendingHistory = history + [
            Transaction(title: "Earlier expense", amount: 10_000, type: .expense, category: .food, date: previousDate)
        ]
        #expect(!MonthlyRecapEngine.isFirstTrackedMonth(transactions: withSpendingHistory, before: monthStart))
    }

    @Test func dismissalStorageKeyUsesYearAndMonth() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let monthStart = calendar.date(from: DateComponents(year: 2026, month: 9, day: 1))!

        #expect(MonthlyRecapDismissal.storageKey(for: monthStart, calendar: calendar) == "2026-09")
    }
}
