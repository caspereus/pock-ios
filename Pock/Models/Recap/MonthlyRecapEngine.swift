//
//  MonthlyRecapEngine.swift
//  Pock
//

import Foundation

/// Read-only engine that turns existing Pock data into a Monthly Recap story.
/// Designed so Yearly Recap / Trip Recap can share the same slide + scene model.
enum MonthlyRecapEngine {
    /// Temporarily hidden from the app UI while the recap feature is being refined.
    static let isEnabled = false

    /// Minimum spending transactions required to show a month's recap.
    static let minimumSpendingCount = 3

    /// Keeps recap eligibility consistent across every entry point.
    static func meetsMinimumTransactionThreshold(_ transactions: [Transaction]) -> Bool {
        transactions.lazy.filter(\.countsAsSpending).count >= minimumSpendingCount
    }

    /// A recap is a user's first month when there is no earlier spending history.
    static func isFirstTrackedMonth(transactions: [Transaction], before date: Date) -> Bool {
        !transactions.contains { $0.countsAsSpending && $0.date < date }
    }

    static func canGenerate(
        month: Date,
        store: TransactionStore,
        calendar: Calendar = .current
    ) -> Bool {
        generate(month: month, store: store, calendar: calendar) != nil
    }

    static func generate(
        month: Date,
        store: TransactionStore,
        calendar: Calendar = .current
    ) -> MonthlyRecapData? {
        let period = InsightPeriod.month
        let interval = period.interval(containing: month, calendar: calendar)

        // Never invent a future month.
        if calendar.compare(interval.start, to: .now, toGranularity: .month) == .orderedDescending {
            return nil
        }

        let transactions = store.transactions(in: interval)
        guard meetsMinimumTransactionThreshold(transactions) else { return nil }
        let spending = transactions.filter(\.countsAsSpending)
        let firstTrackedMonth = isFirstTrackedMonth(
            transactions: store.transactions,
            before: interval.start
        )

        let totalSpent = store.totalExpense(in: interval)
        guard totalSpent > 0 else { return nil }

        let monthName = month.localizedFormatted(.dateTime.month(.wide))
        let year = calendar.component(.year, from: month)
        let isCurrent = period.isCurrent(month, calendar: calendar)
        let monthTitle = isCurrent
            ? L10n.string("This month")
            : month.localizedFormatted(.dateTime.month(.wide).year())

        let dayTotals = store.expenseTotals(in: interval, by: .day)
            .map { (date: $0.0, amount: $0.1) }
        let categories = store.expensesByCategory(in: interval)

        let topCategory: MonthlyRecapCategoryStat? = {
            guard let first = categories.first, first.1 > 0 else { return nil }
            return MonthlyRecapCategoryStat(
                category: first.0,
                amount: first.1,
                share: first.1 / totalSpent
            )
        }()

        let previousDate = period.shifting(month, by: -1, calendar: calendar)
        let comparison = buildComparison(
            totalSpent: totalSpent,
            previousDate: previousDate,
            store: store,
            calendar: calendar
        )

        let funBehavior = buildFunBehavior(spending: spending)
        let biggestDay = buildBiggestDay(dayTotals: dayTotals, calendar: calendar)
        let goals = buildGoals(store: store, interval: interval)
        let insight = buildInsight(
            spending: spending,
            totalSpent: totalSpent,
            topCategory: topCategory,
            dayTotals: dayTotals,
            calendar: calendar
        )

        let highlights = buildHighlights(
            monthName: monthName,
            totalSpent: totalSpent,
            compactTotal: store.compactAxisString(totalSpent),
            formattedTotal: store.format(totalSpent),
            topCategory: topCategory,
            funBehavior: funBehavior,
            comparison: comparison,
            goals: goals,
            store: store
        )

        let slides = buildSlides(
            topCategory: topCategory,
            funBehavior: funBehavior,
            biggestDay: biggestDay,
            comparison: comparison,
            goals: goals,
            insight: insight
        )

        guard slides.count >= 3 else { return nil }

        return MonthlyRecapData(
            monthStart: interval.start,
            interval: interval,
            monthName: monthName,
            monthTitle: monthTitle,
            year: year,
            isCurrentMonth: isCurrent,
            isFirstTrackedMonth: firstTrackedMonth,
            totalSpent: totalSpent,
            spendingCount: spending.count,
            dayTotals: dayTotals,
            topCategory: topCategory,
            funBehavior: funBehavior,
            biggestDay: biggestDay,
            comparison: comparison,
            goals: goals,
            insight: insight,
            highlights: highlights,
            slides: slides,
            compactTotalText: store.compactAxisString(totalSpent),
            formattedTotalText: store.format(totalSpent)
        )
    }

    // MARK: - Slides

    private static func buildSlides(
        topCategory: MonthlyRecapCategoryStat?,
        funBehavior: MonthlyRecapFunBehavior?,
        biggestDay: MonthlyRecapBiggestDay?,
        comparison: MonthlyRecapComparison?,
        goals: MonthlyRecapGoalsSummary?,
        insight: MonthlyRecapInsight?
    ) -> [MonthlyRecapSlide] {
        var slides: [MonthlyRecapSlide] = [.init(type: .intro), .init(type: .totalSpending)]

        if topCategory != nil { slides.append(.init(type: .topCategory)) }
        if funBehavior != nil { slides.append(.init(type: .funBehavior)) }
        if biggestDay != nil { slides.append(.init(type: .biggestDay)) }
        if comparison != nil { slides.append(.init(type: .monthComparison)) }
        if goals != nil { slides.append(.init(type: .goals)) }
        if insight != nil { slides.append(.init(type: .insight)) }

        slides.append(.init(type: .finale))
        return slides
    }

    // MARK: - Comparison

    private static func buildComparison(
        totalSpent: Double,
        previousDate: Date?,
        store: TransactionStore,
        calendar: Calendar
    ) -> MonthlyRecapComparison? {
        guard let previousDate else { return nil }
        let previousInterval = InsightPeriod.month.interval(containing: previousDate, calendar: calendar)
        let previousTotal = store.totalExpense(in: previousInterval)
        guard previousTotal > 0 else { return nil }

        let delta = totalSpent - previousTotal
        let percent = (delta / previousTotal) * 100
        let isSame = abs(percent) < 1.5

        return MonthlyRecapComparison(
            previousTotal: previousTotal,
            percentChange: percent,
            previousMonthName: previousDate.localizedFormatted(.dateTime.month(.wide)),
            isLess: percent < 0,
            isSame: isSame
        )
    }

    // MARK: - Fun behavior

    private static func buildFunBehavior(
        spending: [Transaction]
    ) -> MonthlyRecapFunBehavior? {
        let coffee = spending.filter { $0.category == .coffee }
        if coffee.count >= 5 {
            let amount = coffee.reduce(0) { $0 + $1.amount }
            return MonthlyRecapFunBehavior(
                kind: .coffee,
                headline: L10n.string("Coffee was basically a subscription"),
                detail: coffee.count == 1
                    ? L10n.string("1 coffee run")
                    : L10n.string("\(coffee.count) coffee runs"),
                count: coffee.count,
                amount: amount,
                category: .coffee,
                merchantTitle: nil
            )
        }

        let food = spending.filter { $0.category == .food }
        if food.count >= 8 {
            let amount = food.reduce(0) { $0 + $1.amount }
            return MonthlyRecapFunBehavior(
                kind: .food,
                headline: L10n.string("You ate out a lot"),
                detail: food.count == 1
                    ? L10n.string("1 food transaction")
                    : L10n.string("\(food.count) food transactions"),
                count: food.count,
                amount: amount,
                category: .food,
                merchantTitle: nil
            )
        }

        let transport = spending.filter { $0.category == .transport }
        if transport.count >= 6 {
            let amount = transport.reduce(0) { $0 + $1.amount }
            return MonthlyRecapFunBehavior(
                kind: .transport,
                headline: L10n.string("Always on the move"),
                detail: transport.count == 1
                    ? L10n.string("1 transport trip")
                    : L10n.string("\(transport.count) transport trips"),
                count: transport.count,
                amount: amount,
                category: .transport,
                merchantTitle: nil
            )
        }

        let shopping = spending.filter { $0.category == .shopping }
        if shopping.count >= 5 {
            let amount = shopping.reduce(0) { $0 + $1.amount }
            return MonthlyRecapFunBehavior(
                kind: .shopping,
                headline: L10n.string("Shopping had a moment"),
                detail: shopping.count == 1
                    ? L10n.string("1 shopping trip")
                    : L10n.string("\(shopping.count) shopping trips"),
                count: shopping.count,
                amount: amount,
                category: .shopping,
                merchantTitle: nil
            )
        }

        // Most-visited merchant (title), only when frequency is meaningful.
        var counts: [String: (count: Int, amount: Double, title: String)] = [:]
        for tx in spending {
            let key = normalizedMerchant(tx.title)
            guard !key.isEmpty else { continue }
            let current = counts[key] ?? (0, 0, tx.title)
            counts[key] = (current.count + 1, current.amount + tx.amount, current.title)
        }

        if let best = counts.values.max(by: { $0.count < $1.count }), best.count >= 4 {
            return MonthlyRecapFunBehavior(
                kind: .merchant,
                headline: L10n.string("Your usual spot"),
                detail: best.count == 1
                    ? L10n.string("1 visit to \(best.title)")
                    : L10n.string("\(best.count) visits to \(best.title)"),
                count: best.count,
                amount: best.amount,
                category: nil,
                merchantTitle: best.title
            )
        }

        return nil
    }

    private static func normalizedMerchant(_ title: String) -> String {
        title
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
    }

    // MARK: - Biggest day

    private static func buildBiggestDay(
        dayTotals: [(Date, Double)],
        calendar: Calendar
    ) -> MonthlyRecapBiggestDay? {
        guard let peak = dayTotals.max(by: { $0.1 < $1.1 }), peak.1 > 0 else { return nil }
        return MonthlyRecapBiggestDay(
            date: peak.0,
            amount: peak.1,
            dayLabel: peak.0.localizedFormatted(.dateTime.month(.wide).day()),
            weekdayLabel: peak.0.localizedFormatted(.dateTime.weekday(.wide))
        )
    }

    // MARK: - Goals

    private static func buildGoals(
        store: TransactionStore,
        interval: DateInterval
    ) -> MonthlyRecapGoalsSummary? {
        let active = store.activeGoals
        guard !active.isEmpty else { return nil }

        let monthSaved = active.reduce(0.0) { sum, goal in
            sum + goal.contributions
                .filter { $0.date >= interval.start && $0.date < interval.end }
                .reduce(0) { $0 + $1.amount }
        }

        // Show when there are goals in progress; highlight month savings when positive.
        return MonthlyRecapGoalsSummary(
            activeCount: active.count,
            monthSaved: max(0, monthSaved),
            goalNames: Array(active.prefix(3).map(\.name))
        )
    }

    // MARK: - Insights (rule-based, deterministic)

    private static func buildInsight(
        spending: [Transaction],
        totalSpent: Double,
        topCategory: MonthlyRecapCategoryStat?,
        dayTotals: [(Date, Double)],
        calendar: Calendar
    ) -> MonthlyRecapInsight? {
        // 1. Trip share
        let tripTagged = spending.filter { $0.tripID != nil }
        let tripTotal = tripTagged.reduce(0) { $0 + $1.amount }
        if totalSpent > 0 {
            let share = tripTotal / totalSpent
            if share >= 0.15, !tripTagged.isEmpty {
                let percent = Int((share * 100).rounded())
                return MonthlyRecapInsight(
                    headline: L10n.string("Trips made up \(percent)% of your spending."),
                    detail: L10n.string("Adventure had a price tag this month.")
                )
            }
        }

        // 2. Weekend vs weekday
        if let weekendInsight = weekendInsight(dayTotals: dayTotals, calendar: calendar) {
            return weekendInsight
        }

        // 3. Top category dominance
        if let top = topCategory, top.share >= 0.35 {
            let percent = Int((top.share * 100).rounded())
            return MonthlyRecapInsight(
                headline: L10n.string("You spent most on \(top.category.title.lowercased()) this month."),
                detail: L10n.string("\(percent)% of spending went there.")
            )
        }

        // 4. End-of-month slowdown / surge
        if let pace = monthPaceInsight(dayTotals: dayTotals) {
            return pace
        }

        // 5. Coffee-as-habit fallback
        let coffeeCount = spending.filter { $0.category == .coffee }.count
        if coffeeCount >= 3 {
            return MonthlyRecapInsight(
                headline: L10n.string("Coffee kept showing up."),
                detail: L10n.string("\(coffeeCount) coffee transactions this month.")
            )
        }

        return nil
    }

    private static func weekendInsight(
        dayTotals: [(Date, Double)],
        calendar: Calendar
    ) -> MonthlyRecapInsight? {
        var weekend = 0.0
        var weekday = 0.0
        var weekendDays = 0
        var weekdayDays = 0

        for (date, amount) in dayTotals {
            let weekdayIndex = calendar.component(.weekday, from: date)
            let isWeekend = weekdayIndex == 1 || weekdayIndex == 7
            if isWeekend {
                weekend += amount
                if amount > 0 { weekendDays += 1 }
            } else {
                weekday += amount
                if amount > 0 { weekdayDays += 1 }
            }
        }

        guard weekendDays >= 2, weekdayDays >= 3 else { return nil }
        let weekendAvg = weekend / Double(max(weekendDays, 1))
        let weekdayAvg = weekday / Double(max(weekdayDays, 1))
        guard weekdayAvg > 0 else { return nil }

        if weekendAvg >= weekdayAvg * 1.25 {
            return MonthlyRecapInsight(
                headline: L10n.string("Weekends were your expensive days."),
                detail: L10n.string("Weekday spending stayed calmer.")
            )
        }
        if weekdayAvg >= weekendAvg * 1.25, weekendAvg > 0 {
            return MonthlyRecapInsight(
                headline: L10n.string("Weekdays carried most of the spending."),
                detail: L10n.string("Weekends were relatively quiet.")
            )
        }
        return nil
    }

    private static func monthPaceInsight(
        dayTotals: [(Date, Double)]
    ) -> MonthlyRecapInsight? {
        guard dayTotals.count >= 9 else { return nil }
        let third = max(dayTotals.count / 3, 1)
        let early = dayTotals.prefix(third).reduce(0.0) { $0 + $1.1 }
        let late = dayTotals.suffix(third).reduce(0.0) { $0 + $1.1 }
        guard early > 0 else { return nil }

        if late <= early * 0.7 {
            return MonthlyRecapInsight(
                headline: L10n.string("Your spending slowed down near the end of the month."),
                detail: L10n.string("The last stretch was quieter.")
            )
        }
        if late >= early * 1.35 {
            return MonthlyRecapInsight(
                headline: L10n.string("Spending picked up toward the end of the month."),
                detail: L10n.string("The closing days were busier.")
            )
        }
        return nil
    }

    // MARK: - Finale highlights

    private static func buildHighlights(
        monthName: String,
        totalSpent: Double,
        compactTotal: String,
        formattedTotal: String,
        topCategory: MonthlyRecapCategoryStat?,
        funBehavior: MonthlyRecapFunBehavior?,
        comparison: MonthlyRecapComparison?,
        goals: MonthlyRecapGoalsSummary?,
        store: TransactionStore
    ) -> [MonthlyRecapHighlight] {
        var items: [MonthlyRecapHighlight] = [
            MonthlyRecapHighlight(
                id: "total",
                style: .amount,
                title: L10n.string("\(compactTotal) tracked"),
                subtitle: nil,
                amountText: formattedTotal,
                hiddenTitle: L10n.string("Month tracked with Pock")
            )
        ]

        if let top = topCategory {
            items.append(
                MonthlyRecapHighlight(
                    id: "category",
                    style: .category,
                    title: L10n.string("#1 \(top.category.title)"),
                    subtitle: store.format(top.amount),
                    amountText: store.format(top.amount),
                    hiddenTitle: L10n.string("\(top.category.title) was your #1 category")
                )
            )
        }

        if let fun = funBehavior {
            items.append(
                MonthlyRecapHighlight(
                    id: "habit",
                    style: .habit,
                    title: fun.detail,
                    subtitle: store.format(fun.amount),
                    amountText: store.format(fun.amount),
                    hiddenTitle: fun.detail
                )
            )
        }

        if let comparison, !comparison.isSame {
            let percent = Int(abs(comparison.percentChange).rounded())
            let title = comparison.isLess
                ? L10n.string("\(percent)% less than \(comparison.previousMonthName)")
                : L10n.string("\(percent)% more than \(comparison.previousMonthName)")
            items.append(
                MonthlyRecapHighlight(
                    id: "comparison",
                    style: .comparison,
                    title: title,
                    subtitle: nil,
                    amountText: nil,
                    hiddenTitle: title
                )
            )
        }

        if let goals {
            let title = goals.activeCount == 1
                ? L10n.string("1 goal in progress")
                : L10n.string("\(goals.activeCount) goals in progress")
            items.append(
                MonthlyRecapHighlight(
                    id: "goals",
                    style: .goals,
                    title: title,
                    subtitle: goals.monthSaved > 0 ? store.format(goals.monthSaved) : nil,
                    amountText: goals.monthSaved > 0 ? store.format(goals.monthSaved) : nil,
                    hiddenTitle: title
                )
            )
        }

        return items
    }
}
