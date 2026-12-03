//
//  AppMonthNavigator.swift
//  Pock
//

import SwiftUI

/// Compact circular icon control for month / pager chrome.
struct AppCircleIconButton: View {
    let systemName: String
    var enabled: Bool = true
    var size: CGFloat = 34
    var fontSize: CGFloat = 13
    let accessibilityLabel: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: fontSize, weight: .semibold))
                .foregroundStyle(enabled ? AppTheme.textPrimary : AppTheme.textSecondary.opacity(0.35))
                .frame(width: size, height: size)
                .background(AppTheme.textPrimary.opacity(enabled ? 0.07 : 0.03), in: Circle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(accessibilityLabel)
    }
}

/// Week / bi-week / month step used by period navigators.
enum AppNavigatorPeriod: Equatable, Hashable {
    case weekly
    case biWeekly
    case monthly

    init(_ budget: BudgetPeriod) {
        switch budget {
        case .weekly: self = .weekly
        case .monthly: self = .monthly
        }
    }

    func interval(containing date: Date, calendar: Calendar = .current) -> DateInterval {
        switch self {
        case .weekly:
            return calendar.dateInterval(of: .weekOfYear, for: date)
                ?? DateInterval(start: calendar.startOfDay(for: date), duration: 86_400)
        case .biWeekly:
            return Self.biWeeklyInterval(containing: date, calendar: calendar)
        case .monthly:
            return calendar.dateInterval(of: .month, for: date)
                ?? DateInterval(start: calendar.startOfDay(for: date), duration: 86_400)
        }
    }

    func date(byAddingSteps value: Int, to date: Date, calendar: Calendar = .current) -> Date? {
        switch self {
        case .weekly:
            return calendar.date(byAdding: .weekOfYear, value: value, to: date)
        case .biWeekly:
            return calendar.date(byAdding: .weekOfYear, value: value * 2, to: date)
        case .monthly:
            return calendar.date(byAdding: .month, value: value, to: date)
        }
    }

    func isSamePeriod(_ lhs: Date, as rhs: Date, calendar: Calendar = .current) -> Bool {
        interval(containing: lhs, calendar: calendar).start
            == interval(containing: rhs, calendar: calendar).start
    }

    /// Stable 14-day buckets aligned to even/odd ISO-style week pairs.
    private static func biWeeklyInterval(containing date: Date, calendar: Calendar) -> DateInterval {
        let weekOfYear = calendar.component(.weekOfYear, from: date)
        let yearForWeek = calendar.component(.yearForWeekOfYear, from: date)
        let startWeek = ((weekOfYear - 1) / 2) * 2 + 1

        var components = DateComponents()
        components.weekOfYear = startWeek
        components.yearForWeekOfYear = yearForWeek
        components.weekday = calendar.firstWeekday

        let start = calendar.date(from: components)
            ?? calendar.dateInterval(of: .weekOfYear, for: date)?.start
            ?? calendar.startOfDay(for: date)
        let end = calendar.date(byAdding: .day, value: 14, to: start)
            ?? start.addingTimeInterval(14 * 86_400)
        return DateInterval(start: start, end: end)
    }
}

/// Prev / next month, week, or bi-week control with centered title + subtitle.
struct AppMonthNavigator: View {
    enum Style {
        /// Full-width card / page chrome.
        case standard
        /// Fits navigation bar principal slot.
        case toolbar
    }

    @Binding var selectedMonth: Date
    var calendar: Calendar = .autoupdatingCurrent
    var style: Style = .standard
    var period: AppNavigatorPeriod = .monthly

    private var isCurrentPeriod: Bool {
        period.isSamePeriod(selectedMonth, as: .now, calendar: calendar)
    }

    private var canGoForward: Bool {
        guard let next = period.date(byAddingSteps: 1, to: selectedMonth, calendar: calendar) else {
            return false
        }
        let nextStart = period.interval(containing: next, calendar: calendar).start
        let currentStart = period.interval(containing: .now, calendar: calendar).start
        return calendar.compare(nextStart, to: currentStart, toGranularity: .day) != .orderedDescending
    }

    private var periodTitle: String {
        switch period {
        case .monthly:
            return isCurrentPeriod
                ? L10n.string("This month")
                : selectedMonth.formatted(.dateTime.month(.wide))
        case .weekly:
            return isCurrentPeriod ? L10n.string("This week") : weekRangeText
        case .biWeekly:
            return isCurrentPeriod ? L10n.string("This bi-week") : weekRangeText
        }
    }

    private var periodSubtitle: String {
        switch period {
        case .monthly:
            return isCurrentPeriod
                ? selectedMonth.formatted(.dateTime.month(.wide).year())
                : selectedMonth.formatted(.dateTime.year())
        case .weekly, .biWeekly:
            return isCurrentPeriod ? weekRangeText : selectedMonth.formatted(.dateTime.year())
        }
    }

    private var weekRangeText: String {
        let interval = period.interval(containing: selectedMonth, calendar: calendar)
        let start = interval.start.formatted(.dateTime.month(.abbreviated).day())
        let endDate = calendar.date(byAdding: .day, value: -1, to: interval.end) ?? interval.end
        let end = endDate.formatted(.dateTime.month(.abbreviated).day())
        return "\(start) – \(end)"
    }

    private var accessibilityPeriodLabel: String {
        switch period {
        case .monthly:
            return selectedMonth.formatted(.dateTime.month(.wide).year())
        case .weekly, .biWeekly:
            return weekRangeText
        }
    }

    private var previousAccessibilityLabel: String {
        switch period {
        case .weekly: L10n.string("Previous week")
        case .biWeekly: L10n.string("Previous bi-week")
        case .monthly: L10n.string("Previous month")
        }
    }

    private var nextAccessibilityLabel: String {
        switch period {
        case .weekly: L10n.string("Next week")
        case .biWeekly: L10n.string("Next bi-week")
        case .monthly: L10n.string("Next month")
        }
    }

    var body: some View {
        switch style {
        case .standard:
            standardBody
        case .toolbar:
            toolbarBody
        }
    }

    private var standardBody: some View {
        HStack {
            AppCircleIconButton(
                systemName: "chevron.left",
                accessibilityLabel: previousAccessibilityLabel
            ) {
                shift(by: -1)
            }

            Spacer(minLength: 8)

            VStack(spacing: 2) {
                Text(periodTitle)
                    .font(.app(size: AppType.headline, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                Text(periodSubtitle)
                    .font(.app(size: AppType.caption, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(accessibilityPeriodLabel)

            Spacer(minLength: 8)

            AppCircleIconButton(
                systemName: "chevron.right",
                enabled: canGoForward,
                accessibilityLabel: nextAccessibilityLabel
            ) {
                shift(by: 1)
            }
        }
    }

    private var toolbarBody: some View {
        HStack(spacing: 10) {
            AppCircleIconButton(
                systemName: "chevron.left",
                size: 28,
                fontSize: 12,
                accessibilityLabel: previousAccessibilityLabel
            ) {
                shift(by: -1)
            }

            VStack(spacing: 1) {
                Text(periodTitle)
                    .font(.app(size: AppType.headline, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                Text(periodSubtitle)
                    .font(.app(size: AppType.caption, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
            }
            .frame(minWidth: 110)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(accessibilityPeriodLabel)

            AppCircleIconButton(
                systemName: "chevron.right",
                enabled: canGoForward,
                size: 28,
                fontSize: 12,
                accessibilityLabel: nextAccessibilityLabel
            ) {
                shift(by: 1)
            }
        }
    }

    private func shift(by value: Int) {
        guard let next = period.date(byAddingSteps: value, to: selectedMonth, calendar: calendar) else {
            return
        }
        if value > 0 {
            let nextStart = period.interval(containing: next, calendar: calendar).start
            let currentStart = period.interval(containing: .now, calendar: calendar).start
            if calendar.compare(nextStart, to: currentStart, toGranularity: .day) == .orderedDescending {
                return
            }
        }
        withAnimation(.snappy(duration: 0.22)) {
            selectedMonth = next
        }
    }
}
