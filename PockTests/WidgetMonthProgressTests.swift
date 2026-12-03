//
//  WidgetMonthProgressTests.swift
//  PockTests
//

import Foundation
import Testing
@testable import Pock

struct WidgetMonthProgressTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US_POSIX")
        calendar.firstWeekday = 1 // Sunday
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    @Test func incomeAheadWhenIncomeGreaterThanExpense() {
        var snapshot = WidgetSnapshot.empty
        snapshot.monthIncome = 100
        snapshot.monthExpense = 40
        #expect(snapshot.isIncomeAhead)
        #expect(!snapshot.isExpenseAhead)
    }

    @Test func expenseAheadWhenExpenseGreaterThanIncome() {
        var snapshot = WidgetSnapshot.empty
        snapshot.monthIncome = 40
        snapshot.monthExpense = 100
        #expect(snapshot.isExpenseAhead)
        #expect(!snapshot.isIncomeAhead)
    }

    @Test func evenWhenIncomeEqualsExpense() {
        var snapshot = WidgetSnapshot.empty
        snapshot.monthIncome = 50
        snapshot.monthExpense = 50
        #expect(!snapshot.isIncomeAhead)
        #expect(!snapshot.isExpenseAhead)
    }

    @Test func monthProgressUsesElapsedDays() {
        var snapshot = WidgetSnapshot.empty
        // September 2026 has 30 days; day 22 → 73%
        let monthStart = calendar.date(from: DateComponents(year: 2026, month: 9, day: 1))!
        let now = calendar.date(from: DateComponents(year: 2026, month: 9, day: 22))!
        snapshot.monthStart = monthStart

        #expect(snapshot.monthDayCount(calendar: calendar) == 30)
        #expect(snapshot.monthElapsedDays(calendar: calendar, now: now) == 22)
        #expect(snapshot.monthProgressPercent(calendar: calendar, now: now) == 73)
    }

    @Test func monthLeadingBlanksAlignToWeekStart() {
        var snapshot = WidgetSnapshot.empty
        // 1 Sep 2026 is a Tuesday. With Sunday-first week, leading blanks = 2.
        let monthStart = calendar.date(from: DateComponents(year: 2026, month: 9, day: 1))!
        snapshot.monthStart = monthStart
        #expect(snapshot.monthLeadingBlanks(calendar: calendar) == 2)
    }
}
