import Foundation
import Testing
@testable import Pock

struct DemoDataTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Jakarta")!
        return calendar
    }

    @Test func everyMonthHasPostedIncomeAndSpendingEvenAtMidnightOnDayOne() {
        for year in [2026, 2027, 2028, 2032] {
            for month in 1...12 {
                let now = calendar.date(from: DateComponents(year: year, month: month, day: 1))!
                let snapshot = PockDemoData.make(now: now, calendar: calendar)
                let current = snapshot.transactions.filter {
                    calendar.isDate($0.date, equalTo: now, toGranularity: .month)
                }
                #expect(current.contains { $0.type == .income })
                #expect(current.contains { $0.type == .expense })
                #expect(snapshot.transactions.filter(\.appearsInActivity).allSatisfy { $0.date <= now })
                #expect(snapshot.transactions.contains {
                    $0.countsAsSpending && $0.date < now
                })
            }
        }
    }

    @Test func shortMonthsAndYearBoundariesKeepRecurringPostsConsistent() {
        for components in [
            DateComponents(year: 2027, month: 2, day: 28, hour: 23),
            DateComponents(year: 2028, month: 2, day: 29, hour: 23),
            DateComponents(year: 2028, month: 3, day: 31, hour: 23),
            DateComponents(year: 2032, month: 1, day: 31, hour: 23),
        ] {
            let now = calendar.date(from: components)!
            let snapshot = PockDemoData.make(now: now, calendar: calendar)
            for recurring in snapshot.recurrings {
                let posts = snapshot.transactions.filter { $0.recurringID == recurring.id }
                #expect(posts.count == 3)
                #expect(recurring.datesToPost(through: now, calendar: calendar).isEmpty)
                #expect(recurring.nextDueDate(calendar: calendar)! > now)
            }
        }
    }

    @Test func refreshOnlyNeededForMissingAnchorOrDifferentMonth() {
        let now = calendar.date(from: DateComponents(year: 2028, month: 1, day: 1))!
        let sameMonth = calendar.date(from: DateComponents(year: 2028, month: 1, day: 20))!
        let previousMonth = calendar.date(byAdding: .second, value: -1, to: now)!
        let previousYear = calendar.date(byAdding: .year, value: -1, to: now)!
        #expect(PockDemoData.needsRefresh(generatedAt: nil, now: now, calendar: calendar))
        #expect(!PockDemoData.needsRefresh(generatedAt: now, now: now, calendar: calendar))
        #expect(!PockDemoData.needsRefresh(generatedAt: now, now: sameMonth, calendar: calendar))
        #expect(PockDemoData.needsRefresh(generatedAt: previousMonth, now: now, calendar: calendar))
        #expect(PockDemoData.needsRefresh(generatedAt: previousYear, now: now, calendar: calendar))
    }

    @Test func monthlyBudgetsStayUnderThroughMonthEnd() {
        for month in 1...12 {
            let dayCount = calendar.range(of: .day, in: .month, for:
                calendar.date(from: DateComponents(year: 2026, month: month, day: 1))!
            )!.count
            let now = calendar.date(
                from: DateComponents(year: 2026, month: month, day: dayCount, hour: 21)
            )!
            let snapshot = PockDemoData.make(now: now, calendar: calendar)
            let monthInterval = calendar.dateInterval(of: .month, for: now)!
            let monthlyLimits = snapshot.budgetLimits.filter { $0.value.period == .monthly }
            let spentByCategory = Dictionary(grouping: snapshot.transactions.filter {
                $0.type == .expense && monthInterval.contains($0.date)
            }, by: \.category).mapValues { $0.reduce(0) { $0 + $1.amount } }

            var totalLimit = 0.0
            var totalSpent = 0.0
            for (category, budget) in monthlyLimits {
                let spent = spentByCategory[category, default: 0]
                totalLimit += budget.amount
                totalSpent += spent
                #expect(
                    spent <= budget.amount,
                    "\(category.title) over in \(month)/2026: \(Int(spent)) > \(Int(budget.amount))"
                )
            }
            #expect(
                totalSpent <= totalLimit,
                "Home monthly remaining over in \(month)/2026: \(Int(totalSpent)) > \(Int(totalLimit))"
            )
        }
    }

    @Test func beforeDemoSnapshotRoundTrips() {
        let snapshot = PockCloudSnapshot(
            updatedAt: Date(timeIntervalSince1970: 1_700_000_000),
            transactions: [],
            recurrings: [],
            goals: [],
            trips: [],
            tripModeEnabled: false,
            currentTripID: nil,
            assets: [],
            accounts: [],
            accountTransfers: [],
            netWorthSnapshots: [],
            budgetLimits: [:],
            currencyCode: "IDR",
            appearance: .system,
            appFont: .system,
            hiddenExpenseCategories: [],
            hiddenIncomeCategories: [],
            notificationSettings: .default,
            userName: "Ada",
            userAge: 28,
            hasCompletedOnboarding: true
        )
        SnapshotSafetyNet.discard(.beforeDemoMode)
        SnapshotSafetyNet.retain(snapshot, reason: .beforeDemoMode)
        #expect(SnapshotSafetyNet.retained(.beforeDemoMode)?.userName == "Ada")
        SnapshotSafetyNet.discard(.beforeDemoMode)
        #expect(SnapshotSafetyNet.retained(.beforeDemoMode) == nil)
    }
}
