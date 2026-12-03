//
//  InsightHighlight.swift
//  Pock
//

import Foundation

struct InsightHighlight: Identifiable, Equatable {
    enum Value: Equatable {
        case amount(Double)
        case text(String)
        case percent(Int)
        case count(Int)
    }

    let id: String
    let title: String
    let value: Value
    let detail: String
    /// Soft 3D illustrated asset (`insight-*`), same family as shortcut icons.
    let imageName: String
}

enum InsightHighlightEngine {
    /// Standing insight cards for the Insight tab. Skips thin samples so empty
    /// periods stay quiet instead of inventing noise.
    static func highlights(
        type: TransactionType,
        period: InsightPeriod,
        date: Date,
        store: TransactionStore,
        includeSavingsRate: Bool,
        calendar: Calendar = .current,
        now: Date = .now
    ) -> [InsightHighlight] {
        let interval = period.interval(containing: date, calendar: calendar)
        let dayTotals = totalsByDay(type: type, in: interval, store: store, calendar: calendar)
        let activeDays = dayTotals.filter { $0.amount > 0 }
        guard !activeDays.isEmpty else { return [] }

        var cards: [InsightHighlight] = []

        if period != .day, let biggest = activeDays.max(by: { $0.amount < $1.amount }) {
            cards.append(
                InsightHighlight(
                    id: "biggest-day",
                    title: type == .expense
                        ? L10n.string("Biggest spend day")
                        : L10n.string("Biggest income day"),
                    value: .amount(biggest.amount),
                    detail: biggest.date.localizedFormatted(.dateTime.weekday(.wide).day().month(.abbreviated)),
                    imageName: "insight-biggest-day"
                )
            )
        }

        if period != .day, let weekday = weekdayPattern(type: type, dayTotals: activeDays, calendar: calendar) {
            cards.append(weekday)
        }

        if period != .day {
            let elapsedDays = max(elapsedDayCount(in: interval, period: period, date: date, calendar: calendar, now: now), 1)
            let total = dayTotals.reduce(0) { $0 + $1.amount }
            if total > 0 {
                let average = total / Double(elapsedDays)
                cards.append(
                    InsightHighlight(
                        id: "daily-average",
                        title: type == .expense
                            ? L10n.string("Daily average")
                            : L10n.string("Daily income average"),
                        value: .amount(average),
                        detail: L10n.string("Across \(elapsedDays) days"),
                        imageName: "insight-daily-average"
                    )
                )
            }
        }

        if let purchases = mostPurchases(type: type, in: interval, store: store) {
            cards.append(purchases)
        }

        if let share = categoryShare(type: type, in: interval, store: store) {
            cards.append(share)
        }

        if includeSavingsRate,
           type == .expense,
           period != .day,
           let savings = savingsRate(in: interval, store: store) {
            cards.append(savings)
        }

        return Array(cards.prefix(5))
    }

    // MARK: - Builders

    private static func mostPurchases(
        type: TransactionType,
        in interval: DateInterval,
        store: TransactionStore
    ) -> InsightHighlight? {
        var counts: [String: (count: Int, title: String)] = [:]

        for transaction in store.transactions(in: interval) where transaction.matches(type) {
            let trimmed = transaction.title.trimmingCharacters(in: .whitespacesAndNewlines)
            let key = normalizedMerchant(trimmed)
            guard !key.isEmpty else { continue }
            let current = counts[key] ?? (0, trimmed)
            counts[key] = (current.count + 1, current.title)
        }

        guard let best = counts.values.max(by: {
            if $0.count != $1.count { return $0.count < $1.count }
            return $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedDescending
        }), best.count >= 3 else {
            return nil
        }

        return InsightHighlight(
            id: "most-purchases",
            title: type == .expense
                ? L10n.string("Most purchases")
                : L10n.string("Most frequent"),
            value: .count(best.count),
            detail: best.title,
            imageName: "insight-most-purchases"
        )
    }

    private static func weekdayPattern(
        type: TransactionType,
        dayTotals: [(date: Date, amount: Double)],
        calendar: Calendar
    ) -> InsightHighlight? {
        guard dayTotals.count >= 3 else { return nil }

        var totals = Array(repeating: 0.0, count: 7)
        var counts = Array(repeating: 0, count: 7)

        for point in dayTotals {
            let index = calendar.component(.weekday, from: point.date) - 1
            guard totals.indices.contains(index) else { continue }
            totals[index] += point.amount
            counts[index] += 1
        }

        var bestIndex: Int?
        var bestAverage = 0.0
        for index in totals.indices where counts[index] > 0 {
            let average = totals[index] / Double(counts[index])
            if average > bestAverage {
                bestAverage = average
                bestIndex = index
            }
        }

        guard let bestIndex, bestAverage > 0 else { return nil }
        let symbols = calendar.weekdaySymbols
        guard symbols.indices.contains(bestIndex) else { return nil }

        return InsightHighlight(
            id: "weekday-pattern",
            title: type == .expense
                ? L10n.string("Most expensive weekday")
                : L10n.string("Strongest income weekday"),
            value: .text(symbols[bestIndex]),
            detail: L10n.string("Highest average so far"),
            imageName: "insight-weekday"
        )
    }

    private static func categoryShare(
        type: TransactionType,
        in interval: DateInterval,
        store: TransactionStore
    ) -> InsightHighlight? {
        let categories = store.totalsByCategory(type: type, in: interval)
        guard let top = categories.first, top.1 > 0 else { return nil }
        let total = categories.reduce(0) { $0 + $1.1 }
        guard total > 0 else { return nil }
        let share = top.1 / total
        guard share >= 0.30 else { return nil }
        let percent = Int((share * 100).rounded())

        return InsightHighlight(
            id: "category-share",
            title: type == .expense
                ? L10n.string("Top spending share")
                : L10n.string("Top income share"),
            value: .percent(percent),
            detail: L10n.string("\(top.0.title) of this period"),
            imageName: "insight-category-share"
        )
    }

    private static func savingsRate(
        in interval: DateInterval,
        store: TransactionStore
    ) -> InsightHighlight? {
        let income = store.total(for: .income, in: interval)
        let expense = store.total(for: .expense, in: interval)
        guard income > 0 else { return nil }
        let rate = ((income - expense) / income) * 100
        guard rate.isFinite else { return nil }
        let percent = Int(rate.rounded())

        return InsightHighlight(
            id: "savings-rate",
            title: L10n.string("Savings rate"),
            value: .percent(percent),
            detail: percent >= 0
                ? L10n.string("Income kept after spending")
                : L10n.string("Spent more than income"),
            imageName: "insight-savings-rate"
        )
    }

    // MARK: - Helpers

    private static func normalizedMerchant(_ title: String) -> String {
        title
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func totalsByDay(
        type: TransactionType,
        in interval: DateInterval,
        store: TransactionStore,
        calendar: Calendar
    ) -> [(date: Date, amount: Double)] {
        var points: [(Date, Double)] = []
        var cursor = interval.start

        while cursor < interval.end {
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            let dayInterval = DateInterval(start: cursor, end: min(next, interval.end))
            let amount = store.total(for: type, in: dayInterval)
            points.append((cursor, amount))
            cursor = next
        }

        return points
    }

    private static func elapsedDayCount(
        in interval: DateInterval,
        period: InsightPeriod,
        date: Date,
        calendar: Calendar,
        now: Date
    ) -> Int {
        let end: Date
        if period.isCurrent(date, calendar: calendar) {
            end = min(now, interval.end)
        } else {
            end = interval.end
        }
        let days = calendar.dateComponents([.day], from: interval.start, to: end).day ?? 0
        return max(days + (period.isCurrent(date, calendar: calendar) ? 1 : 0), 1)
    }
}
