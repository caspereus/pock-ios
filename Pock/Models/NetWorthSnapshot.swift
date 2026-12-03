//
//  NetWorthSnapshot.swift
//  Pock
//

import Foundation

struct NetWorthSnapshot: Identifiable, Codable, Equatable {
    var id: UUID
    var date: Date
    var value: Double

    init(id: UUID = UUID(), date: Date, value: Double) {
        self.id = id
        self.date = date
        self.value = value
    }
}

struct NetWorthChartPoint: Identifiable, Equatable {
    var id: Date { date }
    let date: Date
    let value: Double
}

enum NetWorthChartPeriod: String, CaseIterable, Identifiable {
    case oneYear
    case ytd
    case threeMonths
    case oneMonth
    case all

    var id: String { rawValue }

    var title: String {
        switch self {
        case .oneYear: L10n.string("1Y")
        case .ytd: L10n.string("YTD")
        case .threeMonths: L10n.string("3M")
        case .oneMonth: L10n.string("1M")
        case .all: L10n.string("All")
        }
    }

    var accessibilityTitle: String {
        switch self {
        case .oneYear: L10n.string("Past 1 year")
        case .ytd: L10n.string("Year to date")
        case .threeMonths: L10n.string("Past 3 months")
        case .oneMonth: L10n.string("Past 1 month")
        case .all: L10n.string("All time")
        }
    }

    func interval(
        containing date: Date = .now,
        calendar: Calendar = .current,
        historyStart: Date? = nil
    ) -> DateInterval {
        let end = date
        let start: Date
        switch self {
        case .oneYear:
            start = calendar.date(byAdding: .year, value: -1, to: end) ?? end
        case .ytd:
            start = calendar.date(from: calendar.dateComponents([.year], from: end)) ?? end
        case .threeMonths:
            start = calendar.date(byAdding: .month, value: -3, to: end) ?? end
        case .oneMonth:
            start = calendar.date(byAdding: .month, value: -1, to: end) ?? end
        case .all:
            start = historyStart ?? calendar.date(byAdding: .year, value: -1, to: end) ?? end
        }
        return DateInterval(start: calendar.startOfDay(for: start), end: end)
    }

    func axisLabel(for date: Date, in interval: DateInterval? = nil) -> String {
        let days = interval.flatMap {
            Calendar.current.dateComponents([.day], from: $0.start, to: $0.end).day
        } ?? 365
        if days <= 45 {
            return date.formatted(.dateTime.month(.abbreviated).day())
        }
        if days > 400 {
            return date.formatted(.dateTime.month(.abbreviated).year(.twoDigits))
        }
        return date.formatted(.dateTime.month(.abbreviated))
    }
}
