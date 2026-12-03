//
//  WeeklySpendingCard.swift
//  Pock
//

import SwiftUI

struct WeeklySpendingCard: View {
    @Environment(TransactionStore.self) private var store

    let date: Date
    let period: InsightPeriod
    let type: TransactionType
    var tripID: UUID? = nil
    var onOpenComparison: (() -> Void)?

    private var calendar: Calendar { .current }

    private var weekCalendar: Calendar {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = .current
        calendar.locale = .current
        return calendar
    }

    private var interval: DateInterval {
        period.interval(containing: date, calendar: calendar)
    }

    private var isCurrentPeriod: Bool {
        period.isCurrent(date, calendar: calendar)
    }

    private var buckets: [AppBarBucket] {
        switch period {
        case .day:
            dailyBuckets
        case .week:
            weekdayBuckets
        case .month:
            monthWeekBuckets
        }
    }

    private var dailyBuckets: [AppBarBucket] {
        let selectedDay = calendar.startOfDay(for: date)
        guard let windowStart = calendar.date(byAdding: .day, value: -6, to: selectedDay) else { return [] }

        var result: [AppBarBucket] = []
        var cursor = windowStart

        while cursor <= selectedDay {
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            let bucketInterval = DateInterval(start: cursor, end: next)
            result.append(
                AppBarBucket(
                    start: cursor,
                    end: next,
                    amount: total(in: bucketInterval),
                    isPrimary: calendar.isDate(cursor, inSameDayAs: selectedDay),
                    isCurrent: calendar.isDate(cursor, inSameDayAs: selectedDay),
                    label: "\(calendar.component(.day, from: cursor))"
                )
            )
            cursor = next
        }

        return result
    }

    private var weekdayBuckets: [AppBarBucket] {
        var result: [AppBarBucket] = []
        var cursor = interval.start
        let today = calendar.startOfDay(for: .now)

        while cursor < interval.end {
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            let bucketInterval = DateInterval(start: cursor, end: next)
            let isToday = calendar.isDate(cursor, inSameDayAs: today)
            result.append(
                AppBarBucket(
                    start: cursor,
                    end: next,
                    amount: total(in: bucketInterval),
                    isPrimary: true,
                    isCurrent: isCurrentPeriod && isToday,
                    label: cursor.formatted(.dateTime.weekday(.narrow))
                )
            )
            cursor = next
        }

        return result
    }

    private var monthWeekBuckets: [AppBarBucket] {
        guard
            let previousMonth = calendar.date(byAdding: .month, value: -1, to: date),
            let previousInterval = calendar.dateInterval(of: .month, for: previousMonth)
        else { return [] }

        let rangeStart = weekCalendar.dateInterval(of: .weekOfYear, for: previousInterval.start)?.start
            ?? previousInterval.start

        let anchor = isCurrentPeriod ? Date.now : interval.end.addingTimeInterval(-1)
        let rangeEnd = weekCalendar.dateInterval(of: .weekOfYear, for: anchor)?.end ?? interval.end

        var result: [AppBarBucket] = []
        var cursor = rangeStart

        while cursor < rangeEnd {
            guard let next = weekCalendar.date(byAdding: .day, value: 7, to: cursor) else { break }
            let bucketInterval = DateInterval(start: cursor, end: next)
            let lastDay = calendar.date(byAdding: .day, value: -1, to: next) ?? cursor
            let first = calendar.component(.day, from: cursor)
            let last = calendar.component(.day, from: lastDay)

            result.append(
                AppBarBucket(
                    start: cursor,
                    end: next,
                    amount: total(in: bucketInterval),
                    isPrimary: bucketInterval.end > interval.start && bucketInterval.start < interval.end,
                    isCurrent: isCurrentPeriod && weekCalendar.isDate(cursor, equalTo: .now, toGranularity: .weekOfYear),
                    label: "\(first) – \(last)"
                )
            )
            cursor = next
        }

        return result
    }

    private var headlineAmount: Double {
        switch period {
        case .day:
            return total(in: interval)
        case .week:
            return total(in: interval)
        case .month:
            if isCurrentPeriod {
                return buckets.first(where: \.isCurrent)?.amount ?? 0
            }
            return buckets.filter(\.isPrimary).reduce(0) { $0 + $1.amount }
        }
    }

    private var title: String {
        switch (period, type, isCurrentPeriod) {
        case (.day, .expense, true): L10n.string("Today's spending")
        case (.day, .income, true): L10n.string("Today's income")
        case (.day, .expense, false): L10n.string("Spending")
        case (.day, .income, false): L10n.string("Income")
        case (.week, .expense, true): L10n.string("This week's spending")
        case (.week, .income, true): L10n.string("This week's income")
        case (.week, .expense, false): L10n.string("Spending this week")
        case (.week, .income, false): L10n.string("Income this week")
        case (.month, .expense, true): L10n.string("This week's spending")
        case (.month, .income, true): L10n.string("This week's income")
        case (.month, .expense, false): L10n.string("Spending this month")
        case (.month, .income, false): L10n.string("Income this month")
        }
    }

    var body: some View {
        Group {
            if let onOpenComparison {
                Button(action: onOpenComparison) {
                    cardContent(showsChevron: true)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Shows \(period.vsTitle(for: date).lowercased())")
            } else {
                cardContent(showsChevron: false)
            }
        }
    }

    private func cardContent(showsChevron: Bool) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.app(size: AppMoneyStyle.cardTitleSize, weight: AppMoneyStyle.cardTitleWeight))
                        .foregroundStyle(AppTheme.textSecondary)

                    AppMoneyText(
                        text: store.display(headlineAmount),
                        style: .card,
                        minimumScaleFactor: 0.6
                    )
                }

                Spacer(minLength: 0)

                if showsChevron {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(AppTheme.textSecondary.opacity(0.7))
                        .padding(.top, 4)
                }
            }

            AppBarChart(
                buckets: buckets,
                axisLabel: { store.compactAxisLabel($0) },
                primaryAccessibilityValue: period == .month ? "This month" : period.title,
                secondaryAccessibilityValue: period == .month ? "Last month" : nil
            )
            .allowsHitTesting(false)

            if period == .month {
                legend
            }
        }
        .padding(AppLayout.card)
        .appOutlined()
        .contentShape(RoundedRectangle(cornerRadius: AppLayout.radius, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(title) \(store.format(headlineAmount))")
    }

    private var legend: some View {
        HStack(spacing: 18) {
            AppChartLegendItem(title: "Last month", swatch: .bar(isCurrent: false))
            AppChartLegendItem(title: "This month", swatch: .bar(isCurrent: true))
        }
        .frame(maxWidth: .infinity)
    }

    private func total(in interval: DateInterval) -> Double {
        store.total(for: type, in: interval, tripID: tripID)
    }
}
