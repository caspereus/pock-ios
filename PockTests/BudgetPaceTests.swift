//
//  BudgetPaceTests.swift
//  PockTests
//

import Foundation
import Testing
@testable import Pock

struct BudgetPaceTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        calendar.firstWeekday = 2
        return calendar
    }

    private func date(_ day: Int, month: Int = 10, year: Int = 2026) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    @Test func monthlyPaceIncludesTodayInDaysLeft() {
        let pace = BudgetPeriod.monthly.pace(around: date(15), calendar: calendar)
        #expect(pace.daysInPeriod == 31)
        #expect(pace.dayIndex == 15)
        #expect(pace.daysLeft == 17)
        #expect(pace.dailySafe(remaining: 170_000) == 10_000)
    }

    @Test func dailySafeIsZeroWhenOverOrEmpty() {
        let pace = BudgetPeriod.monthly.pace(around: date(10), calendar: calendar)
        #expect(pace.dailySafe(remaining: 0) == 0)
        #expect(pace.dailySafe(remaining: -25_000) == 0)
    }

    @Test func dailySafeFloorsPartialUnits() {
        let pace = BudgetPeriod.monthly.pace(around: date(24), calendar: calendar)
        #expect(pace.daysLeft == 8)
        #expect(pace.dailySafe(remaining: 50_000) == 6_250)
        #expect(pace.dailySafe(remaining: 50_001) == 6_250)
    }

    @Test func weeklyPaceUsesContainingWeek() {
        // 24 Oct 2026 is a Saturday; week starting Monday 19 Oct.
        let pace = BudgetPeriod.weekly.pace(around: date(24), calendar: calendar)
        #expect(pace.daysInPeriod == 7)
        #expect(pace.dayIndex == 6)
        #expect(pace.daysLeft == 2)
        #expect(pace.dailySafe(remaining: 20_000) == 10_000)
    }
}
