//
//  InsightPeriod.swift
//  Pock
//

import Foundation

enum InsightPeriod: String, CaseIterable, Identifiable {
    case day
    case week
    case month

    var id: String { rawValue }

    var title: String {
        switch self {
        case .day: L10n.string("Day")
        case .week: L10n.string("Week")
        case .month: L10n.string("Month")
        }
    }

    var calendarComponent: Calendar.Component {
        switch self {
        case .day: .day
        case .week: .weekOfYear
        case .month: .month
        }
    }

    func interval(containing date: Date, calendar: Calendar = .current) -> DateInterval {
        calendar.dateInterval(of: calendarComponent, for: date)
            ?? DateInterval(start: calendar.startOfDay(for: date), duration: 86_400)
    }

    func isCurrent(_ date: Date, calendar: Calendar = .current) -> Bool {
        calendar.isDate(date, equalTo: .now, toGranularity: calendarComponent)
    }

    func canGoForward(from date: Date, calendar: Calendar = .current) -> Bool {
        guard let next = calendar.date(byAdding: calendarComponent, value: 1, to: date) else { return false }
        return calendar.compare(next, to: .now, toGranularity: calendarComponent) != .orderedDescending
    }

    func shifting(_ date: Date, by offset: Int, calendar: Calendar = .current) -> Date? {
        calendar.date(byAdding: calendarComponent, value: offset, to: date)
    }

    func shortLabel(for date: Date, calendar: Calendar = .current) -> String {
        switch self {
        case .day:
            if calendar.isDateInToday(date) { return L10n.string("Today") }
            if calendar.isDateInYesterday(date) { return L10n.string("Yesterday") }
            return date.localizedFormatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
        case .week:
            return compactRangeLabel(for: date, calendar: calendar)
        case .month:
            return date.localizedFormatted(.dateTime.month(.abbreviated).year())
        }
    }

    func accessibilityLabel(for date: Date, calendar: Calendar = .current) -> String {
        switch self {
        case .day:
            date.localizedFormatted(.dateTime.weekday(.wide).month(.wide).day().year())
        case .week:
            rangeAccessibilityLabel(for: date, calendar: calendar)
        case .month:
            date.localizedFormatted(.dateTime.month(.wide).year())
        }
    }

    func detailLabel(for date: Date, calendar: Calendar = .current) -> String {
        if isCurrent(date, calendar: calendar) {
            return currentHeadline
        }

        switch self {
        case .day:
            return date.localizedFormatted(.dateTime.weekday(.wide).month(.wide).day())
        case .week:
            return compactRangeLabel(for: date, calendar: calendar)
        case .month:
            return date.localizedFormatted(.dateTime.month(.wide).year())
        }
    }

    var currentHeadline: String {
        switch self {
        case .day: L10n.string("Today")
        case .week: L10n.string("This week")
        case .month: L10n.string("This month")
        }
    }

    var previousCurrentHeadline: String {
        switch self {
        case .day: L10n.string("Yesterday")
        case .week: L10n.string("Last week")
        case .month: L10n.string("Last month")
        }
    }

    func previousHeadline(for date: Date, calendar: Calendar = .current) -> String {
        guard let previous = shifting(date, by: -1, calendar: calendar) else {
            return previousCurrentHeadline
        }

        if isCurrent(date, calendar: calendar) {
            if self == .month {
                return previous.localizedFormatted(.dateTime.month(.wide))
            }
            return previousCurrentHeadline
        }

        switch self {
        case .day:
            return previous.localizedFormatted(.dateTime.month(.abbreviated).day())
        case .week:
            return compactRangeLabel(for: previous, calendar: calendar)
        case .month:
            if calendar.isDate(previous, equalTo: date, toGranularity: .year) {
                return previous.localizedFormatted(.dateTime.month(.wide))
            }
            return previous.localizedFormatted(.dateTime.month(.wide).year())
        }
    }

    func vsTitle(for date: Date, calendar: Calendar = .current) -> String {
        if isCurrent(date, calendar: calendar) {
            switch self {
            case .day: return L10n.string("Today vs yesterday")
            case .week: return L10n.string("This vs last week")
            case .month: return L10n.string("This vs last month")
            }
        }

        let previous = previousHeadline(for: date, calendar: calendar)
        switch self {
        case .day:
            return L10n.string("\(date.localizedFormatted(.dateTime.month(.abbreviated).day())) vs \(previous)")
        case .week:
            return L10n.string("\(compactRangeLabel(for: date, calendar: calendar)) vs prior")
        case .month:
            return L10n.string("\(date.localizedFormatted(.dateTime.month(.abbreviated))) vs \(previous)")
        }
    }

    func emptyCopy(type: TransactionType, date: Date, calendar: Calendar = .current) -> String {
        if isCurrent(date, calendar: calendar) {
            switch (self, type) {
            case (.day, .expense): return L10n.string("No expenses today.")
            case (.day, .income): return L10n.string("No income today.")
            case (.week, .expense): return L10n.string("No expenses this week.")
            case (.week, .income): return L10n.string("No income this week.")
            case (.month, .expense): return L10n.string("No expenses this month.")
            case (.month, .income): return L10n.string("No income this month.")
            }
        }

        switch (self, type) {
        case (.day, .expense):
            return L10n.string("No expenses on \(date.localizedFormatted(.dateTime.month(.abbreviated).day())).")
        case (.day, .income):
            return L10n.string("No income on \(date.localizedFormatted(.dateTime.month(.abbreviated).day())).")
        case (.week, .expense):
            return L10n.string("No expenses this week.")
        case (.week, .income):
            return L10n.string("No income this week.")
        case (.month, .expense):
            return L10n.string("No expenses this month.")
        case (.month, .income):
            return L10n.string("No income this month.")
        }
    }

    var previousStepLabel: String {
        switch self {
        case .day: L10n.string("Previous day")
        case .week: L10n.string("Previous week")
        case .month: L10n.string("Previous month")
        }
    }

    var nextStepLabel: String {
        switch self {
        case .day: L10n.string("Next day")
        case .week: L10n.string("Next week")
        case .month: L10n.string("Next month")
        }
    }

    func compactRangeLabel(for date: Date, calendar: Calendar = .current) -> String {
        let bounds = rangeBounds(containing: date, calendar: calendar)
        let startDay = calendar.component(.day, from: bounds.start)
        let endDay = calendar.component(.day, from: bounds.end)

        if calendar.isDate(bounds.start, equalTo: bounds.end, toGranularity: .month) {
            return "\(startDay)–\(endDay) \(bounds.start.localizedFormatted(.dateTime.month(.abbreviated)))"
        }

        return "\(startDay) \(bounds.start.localizedFormatted(.dateTime.month(.abbreviated)))–\(endDay) \(bounds.end.localizedFormatted(.dateTime.month(.abbreviated)))"
    }

    private func rangeAccessibilityLabel(for date: Date, calendar: Calendar) -> String {
        let bounds = rangeBounds(containing: date, calendar: calendar)
        let start = bounds.start.localizedFormatted(.dateTime.month(.wide).day())
        let end = bounds.end.localizedFormatted(.dateTime.month(.wide).day().year())
        return L10n.string("\(start) to \(end)")
    }

    private func rangeBounds(containing date: Date, calendar: Calendar) -> (start: Date, end: Date) {
        let interval = interval(containing: date, calendar: calendar)
        let end = calendar.date(byAdding: .day, value: -1, to: interval.end) ?? interval.start
        return (interval.start, end)
    }
}
