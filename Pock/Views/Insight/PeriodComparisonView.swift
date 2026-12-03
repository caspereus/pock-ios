//
//  PeriodComparisonView.swift
//  Pock
//

import SwiftUI

private struct CategoryRoute: Hashable {
    let type: TransactionType
    let category: SpendCategory
}

private struct CategoryDelta: Identifiable {
    let type: TransactionType
    let category: SpendCategory
    let current: Double
    let previous: Double

    var id: String { "\(type.rawValue)-\(category.rawValue)" }
    var delta: Double { current - previous }
    var absDelta: Double { abs(delta) }
}

private struct TypeTotals {
    let type: TransactionType
    let current: Double
    let previous: Double
    let comparablePrevious: Double
    let categories: [CategoryDelta]

    var delta: Double { current - comparablePrevious }
    var hasData: Bool { current > 0 || previous > 0 }
}

struct PeriodComparisonView: View {
    @Environment(TransactionStore.self) private var store

    let date: Date
    let period: InsightPeriod
    var tripID: UUID? = nil

    @State private var selectedCategory: CategoryRoute?

    private var calendar: Calendar { .current }

    private var isCurrentPeriod: Bool {
        period.isCurrent(date, calendar: calendar)
    }

    private var currentInterval: DateInterval {
        period.interval(containing: date, calendar: calendar)
    }

    private var previousDate: Date {
        period.shifting(date, by: -1, calendar: calendar) ?? date
    }

    private var previousInterval: DateInterval {
        period.interval(containing: previousDate, calendar: calendar)
    }

    private var elapsed: TimeInterval {
        let end = isCurrentPeriod ? Date.now : currentInterval.end
        return max(min(end, currentInterval.end).timeIntervalSince(currentInterval.start), 1)
    }

    private var isIncomplete: Bool {
        isCurrentPeriod && Date.now < currentInterval.end
    }

    private var comparablePreviousInterval: DateInterval {
        guard isIncomplete else { return previousInterval }
        let end = min(previousInterval.start.addingTimeInterval(elapsed), previousInterval.end)
        return DateInterval(start: previousInterval.start, end: end)
    }

    private var currentLabel: String {
        isCurrentPeriod ? period.currentHeadline : period.detailLabel(for: date, calendar: calendar)
    }

    private var previousLabel: String {
        period.previousHeadline(for: date, calendar: calendar)
    }

    private var comparablePreviousLabel: String {
        guard isIncomplete else { return previousLabel }
        switch period {
        case .day: return "Same time yesterday"
        case .week: return "Same time last week"
        case .month: return "First \(elapsedDays) days of \(previousLabel)"
        }
    }

    private var elapsedDays: Int {
        switch period {
        case .day:
            return 1
        case .week:
            return max((calendar.dateComponents([.day], from: currentInterval.start, to: Date.now).day ?? 0) + 1, 1)
        case .month:
            let end = min(Date.now, currentInterval.end.addingTimeInterval(-1))
            return calendar.component(.day, from: end)
        }
    }

    private var periodDayCount: Int {
        max(calendar.dateComponents([.day], from: currentInterval.start, to: currentInterval.end).day ?? 1, 1)
    }

    private var spending: TypeTotals { totals(for: .expense) }
    private var income: TypeTotals { totals(for: .income) }

    private var currentBalance: Double { income.current - spending.current }
    private var comparablePreviousBalance: Double {
        income.comparablePrevious - spending.comparablePrevious
    }
    private var previousBalance: Double { income.previous - spending.previous }

    private var hasData: Bool {
        spending.hasData || (!store.showSpendingOnly && income.hasData)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppLayout.section) {
                if hasData {
                    heroCard
                    comparisonCard
                    if isIncomplete,
                       projected(for: spending) != nil
                        || (!store.showSpendingOnly && projected(for: income) != nil) {
                        paceSection
                    }
                    if isIncomplete, hasFullPreviousDifference {
                        fullPreviousSection
                    }
                    typeSection(spending)
                    if !store.showSpendingOnly {
                        typeSection(income)
                    }
                } else {
                    emptyState
                }
            }
            .padding(.horizontal, AppLayout.screen)
            .padding(.top, AppLayout.pageContentTop)
            .padding(.bottom, AppLayout.screenBottom)
            .appReadableWidth()
        }
        .background(AppTheme.background.ignoresSafeArea())
        .navigationTitle(period.vsTitle(for: date, calendar: calendar))
        .navigationBarTitleDisplayMode(.inline)
        .hidesSystemTabBar()
        .navigationDestination(item: $selectedCategory) { route in
            let currentAmount = amount(for: route.category, type: route.type, in: currentInterval)
            let useCurrent = currentAmount > 0
            CategoryTransactionsView(
                type: route.type,
                category: route.category,
                interval: useCurrent ? currentInterval : previousInterval,
                periodLabel: useCurrent ? currentLabel : previousLabel,
                tripID: tripID
            )
        }
    }

    // MARK: - Hero

    private var heroCard: some View {
        let tint = deltaTint(for: spending)
        let similar = abs(spending.delta) < 0.5
        return VStack(alignment: .leading, spacing: 8) {
            Text(currentLabel)
                .font(.app(size: AppType.headline, weight: .semibold))
                .foregroundStyle(AppTheme.textSecondary)

            AppMoneyText(text: store.display(spending.current), style: .hero)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    AppIcon(deltaIcon(spending.delta), size: 10)
                    Text(heroDeltaPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
                .font(.app(size: AppType.footnote, weight: .medium))
                .foregroundStyle(similar ? AppTheme.textSecondary : tint)

                Text(heroDeltaContext)
                    .font(.app(size: AppType.footnote, weight: .regular))
                    .foregroundStyle(AppTheme.textSecondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .privacySensitive()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(AppLayout.card)
        .appInsightSurface()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(currentLabel) spending \(store.format(spending.current)). \(heroDeltaAccessibility)")
    }

    /// Short tinted line: amount + direction + percent. Period context sits below.
    private var heroDeltaPrimary: String {
        if abs(spending.delta) < 0.5 { return "Same" }
        let amount = store.format(abs(spending.delta))
        let direction = spending.delta > 0 ? "more" : "less"
        let base = "\(amount) \(direction)"
        if let percent = percentString(delta: spending.delta, previous: spending.comparablePrevious) {
            return "\(base) · \(percent)"
        }
        return base
    }

    private var heroDeltaContext: String {
        abs(spending.delta) < 0.5
            ? "as \(heroComparedLabel)"
            : "vs \(heroComparedLabel)"
    }

    /// Quiet period noun under the tinted delta — lowercase when incomplete so it reads as context.
    private var heroComparedLabel: String {
        guard isIncomplete else { return previousLabel }
        switch period {
        case .day: return "same time yesterday"
        case .week: return "same time last week"
        case .month: return "first \(elapsedDays) days of \(previousLabel)"
        }
    }

    private var heroDeltaAccessibility: String {
        if abs(spending.delta) < 0.5 {
            return "Same as \(heroComparedLabel)"
        }
        let amount = store.format(abs(spending.delta))
        let direction = spending.delta > 0 ? "more" : "less"
        let base = "\(amount) \(direction) than \(heroComparedLabel)"
        if let percent = percentString(delta: spending.delta, previous: spending.comparablePrevious) {
            return "\(base), \(percent)"
        }
        return base
    }

    // MARK: - Comparison

    private var comparisonCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 16) {
                AppChartLegendItem(title: comparablePreviousLabel, swatch: .bar(isCurrent: false))
                AppChartLegendItem(title: currentLabel, swatch: .bar(isCurrent: true))
            }
            .padding(.horizontal, AppLayout.card)
            .padding(.top, 16)
            .padding(.bottom, 12)

            VStack(spacing: 18) {
                comparisonMetric(
                    title: "Spending",
                    current: spending.current,
                    previous: spending.comparablePrevious,
                    tint: AppTheme.textPrimary,
                    signed: false
                )

                if !store.showSpendingOnly {
                    comparisonMetric(
                        title: "Income",
                        current: income.current,
                        previous: income.comparablePrevious,
                        tint: AppTheme.income,
                        signed: false
                    )

                    comparisonMetric(
                        title: "Balance",
                        current: currentBalance,
                        previous: comparablePreviousBalance,
                        tint: balanceColor(currentBalance),
                        signed: true,
                        showsBars: false
                    )
                }
            }
            .padding(.horizontal, AppLayout.card)
            .padding(.bottom, 16)

            if !store.showSpendingOnly {
                DashedRule()
                    .padding(.horizontal, 14)

                VStack(spacing: 12) {
                    deltaLine(title: "Income", totals: income)
                    balanceDeltaLine
                }
                .padding(.horizontal, AppLayout.card)
                .padding(.vertical, 14)
            }
        }
        .appInsightSurface()
        .accessibilityElement(children: .contain)
    }

    private func comparisonMetric(
        title: String,
        current: Double,
        previous: Double,
        tint: Color,
        signed: Bool,
        showsBars: Bool = true
    ) -> some View {
        let maxAmount = max(abs(current), abs(previous), 1)

        return VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.app(size: AppType.headline, weight: .semibold))
                .foregroundStyle(AppTheme.textSecondary)

            HStack(alignment: .firstTextBaseline) {
                Text(store.display(previous, signed: signed))
                    .font(.app(size: AppType.display, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentTransition(.numericText())
                    .privacySensitive()

                Text(store.display(current, signed: signed))
                    .font(.app(size: AppType.display, weight: .bold, design: .rounded))
                    .foregroundStyle(tint)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .contentTransition(.numericText())
                    .privacySensitive()
            }

            if showsBars {
                HStack(spacing: 10) {
                    comparisonBarFill(amount: abs(previous), maxAmount: maxAmount, isCurrent: false)
                    comparisonBarFill(amount: abs(current), maxAmount: maxAmount, isCurrent: true)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "\(title). \(comparablePreviousLabel) \(store.format(previous, signed: signed)). \(currentLabel) \(store.format(current, signed: signed))"
        )
    }

    private func comparisonBarFill(amount: Double, maxAmount: Double, isCurrent: Bool) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(AppTheme.track)
                Capsule()
                    .fill(isCurrent ? AppTheme.chartCurrent : AppTheme.chartPrevious)
                    .overlay {
                        if !isCurrent {
                            DiagonalHatch(spacing: 3.5)
                                .clipShape(Capsule())
                        }
                    }
                    .frame(width: amount > 0 ? max(geo.size.width * amount / maxAmount, 4) : 0)
            }
        }
        .frame(height: 8)
        .accessibilityHidden(true)
    }

    private func deltaLine(title: String, totals: TypeTotals) -> some View {
        let tint = deltaTint(for: totals)
        return HStack(spacing: 10) {
            AppIcon(deltaIcon(totals.delta), size: 11)
                .foregroundStyle(tint)
                .frame(width: 28, height: 28)
                .background(tint.opacity(0.14), in: Circle())

            Text(title)
                .font(.app(size: AppType.headline, weight: .semibold))
                .foregroundStyle(AppTheme.textPrimary)

            Spacer(minLength: 8)

            Text(deltaHeadline(for: totals))
                .font(.app(size: AppType.footnote, weight: .semibold))
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .privacySensitive()
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title) \(deltaHeadline(for: totals))")
    }

    private var balanceDeltaLine: some View {
        let delta = currentBalance - comparablePreviousBalance
        let tint = balanceDeltaTint(delta)
        return HStack(spacing: 10) {
            AppIcon(deltaIcon(delta), size: 11)
                .foregroundStyle(tint)
                .frame(width: 28, height: 28)
                .background(tint.opacity(0.14), in: Circle())

            Text("Balance")
                .font(.app(size: AppType.headline, weight: .semibold))
                .foregroundStyle(AppTheme.textPrimary)

            Spacer(minLength: 8)

            Text(balanceDeltaHeadline(delta))
                .font(.app(size: AppType.footnote, weight: .semibold))
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .privacySensitive()
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Balance \(balanceDeltaHeadline(delta))")
    }

    // MARK: - Pace

    private var paceSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            AppSectionHeader("Pace")

            VStack(spacing: 0) {
                if let projected = projected(for: spending) {
                    paceRow(title: "Spending", totals: spending, projected: projected)
                }
                if !store.showSpendingOnly,
                   projected(for: spending) != nil,
                   projected(for: income) != nil {
                    DashedRule()
                        .padding(.horizontal, 14)
                }
                if !store.showSpendingOnly, let projected = projected(for: income) {
                    paceRow(title: "Income", totals: income, projected: projected)
                }
            }
            .appInsightSurface()
        }
    }

    private func paceRow(title: String, totals: TypeTotals, projected: Double) -> some View {
        let delta = projected - totals.previous
        let similar = abs(delta) < 0.5
        let faster = delta > 0.5
        let verb = totals.type == .expense ? "spend" : "earn"
        let tint: Color = {
            if similar { return AppTheme.textSecondary }
            if totals.type == .expense { return faster ? AppTheme.expense : AppTheme.income }
            return faster ? AppTheme.income : AppTheme.textSecondary
        }()

        let detail: String = {
            if similar { return "On pace with \(previousLabel)" }
            return "On pace to \(verb) \(store.format(abs(delta))) \(faster ? "more" : "less")"
        }()

        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.app(size: AppType.headline, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
                Spacer(minLength: 8)
                AppMoneyText(text: store.display(projected), style: .display)
            }
            Text(detail)
                .font(.app(size: AppType.footnote, weight: .medium))
                .foregroundStyle(tint)
                .privacySensitive()
        }
        .padding(AppLayout.card)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title) on pace for \(store.format(projected)). \(detail)")
    }

    // MARK: - Full previous

    private var hasFullPreviousDifference: Bool {
        abs(spending.previous - spending.comparablePrevious) >= 0.5
            || (!store.showSpendingOnly && abs(income.previous - income.comparablePrevious) >= 0.5)
    }

    private var fullPreviousSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Full \(previousLabel)")
                .font(.app(size: AppType.title, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)

            VStack(spacing: 0) {
                if !store.showSpendingOnly {
                    fullPreviousRow(
                        title: "Income",
                        amount: income.previous,
                        signed: false,
                        color: AppTheme.income
                    )
                    AppMetricDivider()
                }
                fullPreviousRow(
                    title: "Spending",
                    amount: spending.previous,
                    signed: false,
                    color: AppTheme.textPrimary
                )
                if !store.showSpendingOnly {
                    AppMetricDivider()
                    fullPreviousRow(
                        title: "Balance",
                        amount: previousBalance,
                        signed: true,
                        color: balanceColor(previousBalance)
                    )
                }
            }
            .appInsightSurface()
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(fullPreviousAccessibility)
    }

    private func fullPreviousRow(
        title: String,
        amount: Double,
        signed: Bool,
        color: Color
    ) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.app(size: AppType.headline, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)
            Spacer(minLength: 8)
            Text(store.display(amount, signed: signed))
                .font(.app(size: AppType.amount, weight: .semibold, design: .rounded))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .privacySensitive()
        }
        .padding(.horizontal, AppLayout.card)
        .padding(.vertical, 12)
    }

    // MARK: - Categories

    @ViewBuilder
    private func typeSection(_ totals: TypeTotals) -> some View {
        if totals.hasData {
            categorySection(totals)
            WeeklySpendingCard(date: date, period: period, type: totals.type, tripID: tripID)
        }
    }

    private func categorySection(_ totals: TypeTotals) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                TypeIcon(type: totals.type, size: AppLayout.compactIcon)
                Text(totals.type == .expense ? "Spending by category" : "Income by category")
                    .font(.app(size: AppType.title, weight: .bold))
                    .foregroundStyle(AppTheme.textPrimary)
            }

            if totals.categories.isEmpty {
                Text("No \(totals.type.title.lowercased()) to compare.")
                    .font(.app(size: AppType.footnote))
                    .foregroundStyle(AppTheme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
                    .appOutlined()
            } else {
                AppGrouped {
                    ForEach(totals.categories) { item in
                        Button {
                            selectedCategory = CategoryRoute(type: item.type, category: item.category)
                        } label: {
                            categoryRow(item)
                        }
                        .buttonStyle(.plain)
                        .appRowSeparator(visible: !totals.categories.isLast(item), inset: 54)
                    }
                }
            }
        }
    }

    private func categoryRow(_ item: CategoryDelta) -> some View {
        let maxAmount = max(item.current, item.previous, 1)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                CategoryIcon(category: item.category, size: AppLayout.compactIcon)

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.category.title)
                        .font(.app(size: AppType.headline, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(1)
                    Text(categoryDeltaText(item))
                        .font(.app(size: AppType.footnote, weight: .medium))
                        .foregroundStyle(categoryDeltaTint(item))
                        .lineLimit(1)
                        .privacySensitive()
                }

                Spacer(minLength: 4)

                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary.opacity(0.7))
            }

            comparisonBar(title: currentLabel, amount: item.current, maxAmount: maxAmount, isCurrent: true)
            comparisonBar(title: previousLabel, amount: item.previous, maxAmount: maxAmount, isCurrent: false)
        }
        .padding(.vertical, AppLayout.rowV)
        .padding(.horizontal, AppLayout.rowH)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Shows \(item.category.title.lowercased()) \(item.type.title.lowercased())")
    }

    private func comparisonBar(title: String, amount: Double, maxAmount: Double, isCurrent: Bool) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.app(size: AppType.caption, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: 86, alignment: .leading)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(AppTheme.track)
                    Capsule()
                        .fill(isCurrent ? AppTheme.chartCurrent : AppTheme.chartPrevious)
                        .overlay {
                            if !isCurrent {
                                DiagonalHatch(spacing: 3.5)
                                    .clipShape(Capsule())
                            }
                        }
                        .frame(width: amount > 0 ? max(geo.size.width * amount / maxAmount, 4) : 0)
                }
            }
            .frame(height: 7)

            Text(store.display(amount))
                .font(.app(size: AppType.caption, weight: .semibold, design: .rounded))
                .foregroundStyle(AppTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: 64, alignment: .trailing)
                .privacySensitive()
        }
    }

    private var emptyState: some View {
        FullPageEmptyState(
            illustration: .insight,
            title: "Nothing to compare",
            subtitle: "Log income or spending in \(currentLabel.lowercased()) or \(previousLabel) to see the difference.",
            fillsBackground: false,
            placement: .scroll
        )
    }

    // MARK: - Data

    private func totals(for type: TransactionType) -> TypeTotals {
        let currentMap = categoryMap(type: type, in: currentInterval)
        let previousMap = categoryMap(type: type, in: comparablePreviousInterval)
        let keys = Set(currentMap.keys).union(previousMap.keys)
        let categories = keys
            .map { category in
                CategoryDelta(
                    type: type,
                    category: category,
                    current: currentMap[category]?.0 ?? 0,
                    previous: previousMap[category]?.0 ?? 0
                )
            }
            .sorted {
                if $0.absDelta != $1.absDelta { return $0.absDelta > $1.absDelta }
                return $0.current > $1.current
            }

        return TypeTotals(
            type: type,
            current: total(type: type, in: currentInterval),
            previous: total(type: type, in: previousInterval),
            comparablePrevious: total(type: type, in: comparablePreviousInterval),
            categories: categories
        )
    }

    private func projected(for totals: TypeTotals) -> Double? {
        guard isIncomplete else { return nil }
        let fraction = elapsed / currentInterval.duration
        guard fraction > 0.02, totals.current > 0 || totals.previous > 0 else { return nil }
        return totals.current / fraction
    }

    private func deltaHeadline(for totals: TypeTotals) -> String {
        if abs(totals.delta) < 0.5 { return "Same" }
        let percent = percentString(delta: totals.delta, previous: totals.comparablePrevious)
        let amount = "\(store.format(abs(totals.delta))) \(totals.delta > 0 ? "more" : "less")"
        return percent.map { "\(amount) · \($0)" } ?? amount
    }

    private func balanceDeltaHeadline(_ delta: Double) -> String {
        if abs(delta) < 0.5 { return "Same" }
        return "\(store.format(abs(delta))) \(delta > 0 ? "higher" : "lower")"
    }

    private func percentString(delta: Double, previous: Double) -> String? {
        guard previous > 0, abs(delta) >= 0.5 else { return nil }
        let percent = (abs(delta) / previous) * 100
        if percent > 0, percent < 1 { return "<1%" }
        return "\(Int(percent.rounded()))%"
    }

    private func deltaTint(for totals: TypeTotals) -> Color {
        if abs(totals.delta) < 0.5 { return AppTheme.textSecondary }
        let more = totals.delta > 0
        if totals.type == .expense {
            return more ? AppTheme.expense : AppTheme.income
        }
        return more ? AppTheme.income : AppTheme.textSecondary
    }

    private func balanceDeltaTint(_ delta: Double) -> Color {
        if abs(delta) < 0.5 { return AppTheme.textSecondary }
        return delta > 0 ? AppTheme.income : AppTheme.expense
    }

    private func balanceColor(_ amount: Double) -> Color {
        if amount > 0.5 { return AppTheme.income }
        if amount < -0.5 { return AppTheme.expense }
        return AppTheme.textPrimary
    }

    private func deltaIcon(_ delta: Double) -> AppIconName {
        if abs(delta) < 0.5 { return .equal }
        return delta > 0 ? .arrowUpRight : .arrowDownRight
    }

    private func categoryDeltaText(_ item: CategoryDelta) -> String {
        if abs(item.delta) < 0.5 {
            return "Same as \(previousLabel.lowercased())"
        }
        if item.previous <= 0 {
            return "New · \(store.format(item.current))"
        }
        if item.current <= 0 {
            return "None · was \(store.format(item.previous))"
        }
        return "\(store.format(abs(item.delta))) \(item.delta > 0 ? "more" : "less")"
    }

    private func categoryDeltaTint(_ item: CategoryDelta) -> Color {
        if abs(item.delta) < 0.5 { return AppTheme.textSecondary }
        let more = item.delta > 0
        if item.type == .expense {
            return more ? AppTheme.expense : AppTheme.income
        }
        return more ? AppTheme.income : AppTheme.textSecondary
    }

    private var fullPreviousAccessibility: String {
        if store.showSpendingOnly {
            return "Full \(previousLabel) spending \(store.format(spending.previous))"
        }
        return "Full \(previousLabel) income \(store.format(income.previous)), spending \(store.format(spending.previous)), balance \(store.format(previousBalance, signed: true))"
    }

    private func total(type: TransactionType, in interval: DateInterval) -> Double {
        store.total(for: type, in: interval, tripID: tripID)
    }

    private func amount(for category: SpendCategory, type: TransactionType, in interval: DateInterval) -> Double {
        categoryMap(type: type, in: interval)[category]?.0 ?? 0
    }

    private func categoryMap(
        type: TransactionType,
        in interval: DateInterval
    ) -> [SpendCategory: (Double, Int)] {
        var totals: [SpendCategory: (Double, Int)] = [:]
        for transaction in store.transactions(in: interval, tripID: tripID) where transaction.matches(type) {
            let current = totals[transaction.category, default: (0, 0)]
            totals[transaction.category] = (current.0 + transaction.amount, current.1 + 1)
        }
        return totals
    }
}

#Preview {
    NavigationStack {
        PeriodComparisonView(date: .now, period: .month)
    }
    .environment(TransactionStore())
    .preferredColorScheme(.light)
}
