//
//  SpendingCalendarView.swift
//  Pock
//

import SwiftUI

struct SpendingCalendarView: View {
    @Environment(TransactionStore.self) private var store

    let month: Date
    var tripID: UUID? = nil

    private var calendar: Calendar { .current }

    private var monthInterval: DateInterval {
        calendar.dateInterval(of: .month, for: month)
            ?? DateInterval(start: calendar.startOfDay(for: month), duration: 86_400)
    }

    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortWeekdaySymbols
        let start = calendar.firstWeekday - 1
        return Array(symbols[start...] + symbols[..<start])
    }

    private var days: [Date?] {
        guard let monthStart = calendar.dateInterval(of: .month, for: month)?.start else { return [] }
        let weekday = calendar.component(.weekday, from: monthStart)
        let leading = (weekday - calendar.firstWeekday + 7) % 7
        let dayCount = calendar.range(of: .day, in: .month, for: month)?.count ?? 0

        var cells: [Date?] = Array(repeating: nil, count: leading)
        for offset in 0..<dayCount {
            cells.append(calendar.date(byAdding: .day, value: offset, to: monthStart))
        }
        while cells.count % 7 != 0 {
            cells.append(nil)
        }
        return cells
    }

    private var activityByDay: [Date: DayActivity] {
        var map: [Date: DayActivity] = [:]
        for transaction in store.transactions(in: monthInterval, tripID: tripID) {
            let day = calendar.startOfDay(for: transaction.date)
            var activity = map[day] ?? DayActivity()
            if transaction.countsAsSpending {
                activity.expense += transaction.amount
            } else if transaction.type == .income {
                activity.income += transaction.amount
            }
            activity.count += 1
            map[day] = activity
        }
        return map
    }

    private var peakExpense: Double {
        activityByDay.values.map(\.expense).max() ?? 0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            AppSectionHeader("Calendar")

            VStack(spacing: 8) {
                weekdayHeader
                calendarGrid
            }

            SpendingCalendarLegend(showsIncome: !store.showSpendingOnly)
        }
        .padding(AppLayout.card)
        .appGrouped()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Spending calendar")
    }

    private var weekdayHeader: some View {
        HStack(spacing: 4) {
            ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                Text(symbol)
                    .font(.app(size: AppType.caption, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var calendarGrid: some View {
        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7),
            spacing: 4
        ) {
            ForEach(Array(days.enumerated()), id: \.offset) { _, date in
                if let date {
                    NavigationLink {
                        DayTransactionsView(date: date, tripID: tripID)
                    } label: {
                        dayCell(date)
                    }
                    .buttonStyle(.plain)
                } else {
                    Color.clear
                        .frame(minHeight: 56)
                }
            }
        }
    }

    private func dayCell(_ date: Date) -> some View {
        let activity = activityByDay[calendar.startOfDay(for: date)] ?? DayActivity()
        return SpendingDayCell(
            dayNumber: calendar.component(.day, from: date),
            isToday: calendar.isDateInToday(date),
            isFuture: date > .now && !calendar.isDateInToday(date),
            expense: activity.expense,
            income: activity.income,
            peakExpense: peakExpense,
            showsIncome: !store.showSpendingOnly,
            amountText: compactAmountText(for: activity),
            accessibilityLabel: accessibilityLabel(
                date: date,
                activity: activity,
                isToday: calendar.isDateInToday(date)
            )
        )
    }

    private func compactAmountText(for activity: DayActivity) -> String? {
        if activity.hasSpending {
            return store.compactAxisLabel(activity.expense)
        }
        if !store.showSpendingOnly, activity.hasIncome {
            return store.compactAxisLabel(activity.income)
        }
        return nil
    }

    private func accessibilityLabel(date: Date, activity: DayActivity, isToday: Bool) -> String {
        let day = date.formatted(.dateTime.weekday(.wide).month(.wide).day())
        let prefix = isToday ? "Today, \(day)" : day

        guard activity.hasActivity else {
            return "\(prefix), no transactions"
        }

        var parts = [prefix]
        if activity.hasSpending {
            parts.append("spent \(store.compactAxisLabel(activity.expense))")
        }
        if !store.showSpendingOnly, activity.hasIncome {
            parts.append("earned \(store.compactAxisLabel(activity.income))")
        }
        parts.append(activity.count == 1 ? "1 transaction" : "\(activity.count) transactions")
        return parts.joined(separator: ", ")
    }
}

private struct DayActivity {
    var expense: Double = 0
    var income: Double = 0
    var count: Int = 0

    var hasSpending: Bool { expense > 0 }
    var hasIncome: Bool { income > 0 }
    var hasActivity: Bool { count > 0 }
}

#Preview {
    NavigationStack {
        SpendingCalendarView(month: .now)
            .padding()
    }
    .environment(TransactionStore())
    .preferredColorScheme(.light)
}
