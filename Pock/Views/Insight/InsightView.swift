//
//  InsightView.swift
//  Pock
//

import SwiftUI

private enum InsightRoute: Hashable {
    case category(SpendCategory)
    case allCategories
    case comparison
}

private struct InsightCategoryItem: Identifiable {
    let category: SpendCategory
    let amount: Double
    let isGroupedOther: Bool

    var id: String { isGroupedOther ? "other-group" : category.rawValue }

    var title: String { isGroupedOther ? L10n.string("Other") : category.title }
}

struct InsightView: View {
    @Environment(TransactionStore.self) private var store
    @Environment(AppTabRouter.self) private var tabs
    @Environment(\.proStore) private var proStore

    @State private var selectedDate: Date = .now
    @AppStorage("pock.insight.period") private var selectedPeriod: InsightPeriod = .month
    @State private var selectedType: TransactionType = .expense
    @State private var destination: InsightRoute?
    @State private var activeRecap: MonthlyRecapData?
    @State private var recapDismissal = MonthlyRecapDismissal.shared

    private var calendar: Calendar { .current }

    private var periodInterval: DateInterval {
        selectedPeriod.interval(containing: selectedDate, calendar: calendar)
    }

    private var periodLabel: String {
        selectedPeriod.detailLabel(for: selectedDate, calendar: calendar)
    }

    private var periodTotal: Double {
        store.total(for: selectedType, in: periodInterval)
    }

    private var categoryHeading: String {
        switch selectedType {
        case .expense: "Highest spending categories"
        case .income: "Highest income categories"
        }
    }

    private var categoryItems: [InsightCategoryItem] {
        let all = store.totalsByCategory(type: selectedType, in: periodInterval)
        guard all.count > 4 else {
            return all.map { InsightCategoryItem(category: $0.0, amount: $0.1, isGroupedOther: false) }
        }

        let top = all.prefix(3).map { InsightCategoryItem(category: $0.0, amount: $0.1, isGroupedOther: false) }
        let rest = all.dropFirst(3).reduce(0) { $0 + $1.1 }
        return top + [InsightCategoryItem(category: .other, amount: rest, isGroupedOther: true)]
    }

    private var patternHighlights: [InsightHighlight] {
        InsightHighlightEngine.highlights(
            type: selectedType,
            period: selectedPeriod,
            date: selectedDate,
            store: store,
            includeSavingsRate: !store.showSpendingOnly
        )
    }

    private var monthlyRecap: MonthlyRecapData? {
        guard MonthlyRecapEngine.isEnabled else { return nil }
        guard selectedPeriod == .month else { return nil }
        guard let recap = MonthlyRecapEngine.generate(month: selectedDate, store: store) else {
            return nil
        }

        // Keep the current month's entry point for the second half only.
        guard !recap.isCurrentMonth || isInSecondHalf(of: .now) else { return nil }
        guard !recapDismissal.isDismissed(recap.monthStart, calendar: store.language.calendar) else {
            return nil
        }
        return recap
    }

    private func isInSecondHalf(of date: Date) -> Bool {
        let day = calendar.component(.day, from: date)
        let daysInMonth = calendar.range(of: .day, in: .month, for: date)?.count ?? 30
        return day > daysInMonth / 2
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    header
                    if store.isPersistenceSuspended {
                        StorageRecoveryBanner {
                            tabs.showStorageRecovery = true
                        }
                    }

                    MonthSummaryCard(
                        date: $selectedDate,
                        period: selectedPeriod,
                        type: $selectedType,
                        onOpenBreakdown: { destination = .allCategories },
                        onOpenComparison: { destination = .comparison }
                    )

                    // Monthly Recap entry point — temporarily disabled.
                    if MonthlyRecapEngine.isEnabled, let monthlyRecap {
                        MonthlyRecapEntryCard(
                            data: monthlyRecap,
                            onOpen: { activeRecap = monthlyRecap },
                            onDismiss: {
                                withAnimation(.snappy(duration: 0.28)) {
                                    recapDismissal.dismiss(
                                        monthlyRecap.monthStart,
                                        calendar: store.language.calendar
                                    )
                                }
                            }
                        )
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }

                    periodActivity

                    categorySection

                    if !patternHighlights.isEmpty {
                        InsightHighlightsSection(highlights: patternHighlights)
                    }

                    if showsForecastCard {
                        SpendingForecastCard(forecast: currentMonthForecast)
                    }

                    WeeklySpendingCard(
                        date: selectedDate,
                        period: selectedPeriod,
                        type: selectedType,
                        onOpenComparison: { destination = .comparison }
                    )
                }
                .padding(.horizontal, AppLayout.screen)
                // Nav is hidden; on Duo the top safe area is often 0 (status sits
                // in the side column), so screenTop (6) lands flush on the bezel.
                .padding(.top, AppLayout.pageContentTop)
                .padding(.bottom, AppLayout.screenBottom)
                .appReadableWidth()
            }
            .background(AppTheme.background.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .sensoryFeedback(.selection, trigger: selectedDate)
            .sensoryFeedback(.selection, trigger: selectedType)
            .sensoryFeedback(.selection, trigger: selectedPeriod)
            .onAppear { lockTypeIfNeeded() }
            .onChange(of: store.showSpendingOnly) { _, _ in
                lockTypeIfNeeded()
            }
            .navigationDestination(item: $destination) { route in
                switch route {
                case .category(let category):
                    CategoryTransactionsView(
                        type: selectedType,
                        category: category,
                        interval: periodInterval,
                        periodLabel: periodLabel
                    )
                case .allCategories:
                    TypeBreakdownView(
                        type: selectedType,
                        interval: periodInterval,
                        periodLabel: periodLabel
                    )
                case .comparison:
                    PeriodComparisonView(
                        date: selectedDate,
                        period: selectedPeriod
                    )
                }
            }
            .fullScreenCover(item: $activeRecap) { recap in
                MonthlyRecapStoryView(data: recap)
                    .environment(store)
            }
        }
    }

    private var currentMonthForecast: SpendingForecast? {
        guard SpendingForecastEngine.isEnabled,
              selectedPeriod == .month,
              selectedType == .expense,
              calendar.isDate(selectedDate, equalTo: .now, toGranularity: .month)
        else { return nil }

        return SpendingForecastEngine.forecast(
            transactions: store.transactions(in: periodInterval),
            calendar: calendar
        )
    }

    private var showsForecastCard: Bool {
        currentMonthForecast != nil || (
            SpendingForecastEngine.isEnabled
                && selectedPeriod == .month
                && selectedType == .expense
                && calendar.isDate(selectedDate, equalTo: .now, toGranularity: .month)
                && periodTotal > 0
        )
    }

    private func lockTypeIfNeeded() {
        guard store.showSpendingOnly, selectedType != .expense else { return }
        selectedType = .expense
    }

    private var header: some View {
        periodPicker
    }

    private var periodPicker: some View {
        AppSegmentedPicker(
            options: Array(InsightPeriod.allCases),
            selection: $selectedPeriod,
            title: { $0.title },
            tint: proStore.headerStyle.themeTint,
            label: "Insight period"
        )
    }

    @ViewBuilder
    private var periodActivity: some View {
        switch selectedPeriod {
        case .day:
            InsightDayActivity(date: selectedDate, type: selectedType)
        case .week:
            InsightWeekStrip(date: selectedDate)
        case .month:
            SpendingCalendarView(month: selectedDate)
        }
    }

    private var categorySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(categoryHeading)
                .font(.app(size: AppType.title, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)

            if categoryItems.isEmpty {
                FullPageEmptyState(
                    title: selectedPeriod.emptyCopy(type: selectedType, date: selectedDate, calendar: calendar),
                    fillsBackground: false,
                    placement: .section
                )
            } else {
                VStack(spacing: 0) {
                    ForEach(categoryItems) { item in
                        Button {
                            destination = item.isGroupedOther ? .allCategories : .category(item.category)
                        } label: {
                            categoryRow(item)
                        }
                        .buttonStyle(.plain)
                        .appRowSeparator(visible: !categoryItems.isLast(item), inset: AppLayout.rowH)
                    }
                }
                .appOutlined()
            }
        }
    }

    private func categoryRow(_ item: InsightCategoryItem) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                CategoryIcon(category: item.category, size: AppLayout.rowIcon)

                VStack(alignment: .leading, spacing: 3) {
                    Text(item.title)
                        .font(.app(size: AppType.headline, weight: .medium))
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(1)

                    Text(store.display(item.amount))
                        .font(.app(size: 19, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .contentTransition(.numericText())
                        .privacySensitive()
                }

                Spacer(minLength: 0)
            }

            HStack(spacing: 8) {
                percentLabel(item.amount)

                Spacer(minLength: 8)

                AppIcon(.arrowRight)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(AppTheme.chartCurrent)
                    .frame(width: 28, height: 28)
                    .background(AppTheme.chartCurrent.opacity(0.12), in: Circle())
            }
        }
        .padding(.horizontal, AppLayout.rowH)
        .padding(.vertical, 14)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint(
            "Shows \(item.isGroupedOther ? "all" : item.title.lowercased()) \(selectedType.title.lowercased())"
        )
    }

    private func percentLabel(_ amount: Double) -> some View {
        HStack(spacing: 4) {
            Text(percentString(amount))
                .font(.app(size: AppType.footnote, weight: .semibold))
                .foregroundStyle(AppTheme.textPrimary)
            Text("of total")
                .font(.app(size: AppType.footnote, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)
        }
    }

    private func percentString(_ amount: Double) -> String {
        guard periodTotal > 0 else { return "0%" }
        let percent = (amount / periodTotal) * 100
        if percent > 0, percent < 1 { return "<1%" }
        return "\(Int(percent.rounded()))%"
    }
}

private struct InsightDayActivity: View {
    @Environment(TransactionStore.self) private var store

    let date: Date
    let type: TransactionType
    var tripID: UUID? = nil

    @State private var selectedTransaction: Transaction?

    private var calendar: Calendar { .current }

    private var transactions: [Transaction] {
        store.transactions(on: date, tripID: tripID).filter { $0.matches(type) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            AppSectionHeader("Transactions") {
                NavigationLink {
                    DayTransactionsView(date: date, tripID: tripID)
                } label: {
                    HStack(spacing: 4) {
                        Text("See all")
                            .font(.app(size: AppType.caption, weight: .semibold))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .semibold))
                    }
                    .foregroundStyle(AppTheme.textSecondary)
                }
                .buttonStyle(.plain)
            }

            if transactions.isEmpty {
                Text(emptyDayCopy)
                    .font(.app(size: 14))
                    .foregroundStyle(AppTheme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
                    .appOutlined()
            } else {
                AppGrouped {
                    ForEach(Array(transactions.enumerated()), id: \.element.id) { index, transaction in
                        Button {
                            selectedTransaction = transaction
                        } label: {
                            TransactionRow(
                                transaction: transaction,
                                formattedAmount: signedText(for: transaction),
                                showsDate: false
                            )
                        }
                        .buttonStyle(.plain)
                        .appRowSeparator(
                            visible: index < transactions.count - 1,
                            inset: AppLayout.listSeparatorInset
                        )
                    }
                }
            }
        }
        .sheet(item: $selectedTransaction) { transaction in
            TransactionDetailView(transactionID: transaction.id)
        }
    }

    private var emptyDayCopy: String {
        switch type {
        case .expense: "No expenses this day."
        case .income: "No income this day."
        }
    }

    private func signedText(for transaction: Transaction) -> String {
        transaction.signedAmountText(store.display(transaction.amount))
    }
}

private struct InsightWeekStrip: View {
    @Environment(TransactionStore.self) private var store

    let date: Date
    var tripID: UUID? = nil

    private var calendar: Calendar { .current }

    private var weekInterval: DateInterval {
        InsightPeriod.week.interval(containing: date, calendar: calendar)
    }

    private var days: [Date] {
        var dates: [Date] = []
        var cursor = weekInterval.start
        while cursor < weekInterval.end {
            dates.append(cursor)
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
        }
        return dates
    }

    private var weekdaySymbols: [String] {
        days.map { $0.formatted(.dateTime.weekday(.narrow)) }
    }

    private var activityByDay: [Date: (expense: Double, income: Double, count: Int)] {
        var map: [Date: (Double, Double, Int)] = [:]
        for transaction in store.transactions(in: weekInterval, tripID: tripID) {
            let day = calendar.startOfDay(for: transaction.date)
            var activity = map[day] ?? (0, 0, 0)
            if transaction.countsAsSpending {
                activity.0 += transaction.amount
            } else if transaction.type == .income {
                activity.1 += transaction.amount
            }
            activity.2 += 1
            map[day] = activity
        }
        return map
    }

    private var peakExpense: Double {
        activityByDay.values.map(\.expense).max() ?? 0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(InsightPeriod.week.detailLabel(for: date, calendar: calendar))
                .font(.app(size: AppType.title, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)

            HStack(spacing: 4) {
                ForEach(Array(days.enumerated()), id: \.offset) { index, day in
                    NavigationLink {
                        DayTransactionsView(date: day, tripID: tripID)
                    } label: {
                        dayCell(day, symbol: weekdaySymbols[index])
                    }
                    .buttonStyle(.plain)
                }
            }

            SpendingCalendarLegend(showsIncome: !store.showSpendingOnly)
        }
        .padding(AppLayout.card)
        .appGrouped()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Week overview")
    }

    private func dayCell(_ date: Date, symbol: String) -> some View {
        let day = calendar.startOfDay(for: date)
        let activity = activityByDay[day] ?? (0, 0, 0)
        let isToday = calendar.isDateInToday(date)

        return SpendingDayCell(
            dayNumber: calendar.component(.day, from: date),
            weekdaySymbol: symbol,
            isToday: isToday,
            isFuture: date > .now && !isToday,
            expense: activity.expense,
            income: activity.income,
            peakExpense: peakExpense,
            showsIncome: !store.showSpendingOnly,
            amountText: compactAmountText(expense: activity.expense, income: activity.income),
            accessibilityLabel: accessibilityLabel(
                date: date,
                expense: activity.expense,
                income: activity.income,
                count: activity.count,
                isToday: isToday
            )
        )
    }

    private func compactAmountText(expense: Double, income: Double) -> String? {
        if expense > 0 {
            return store.compactAxisLabel(expense)
        }
        if !store.showSpendingOnly, income > 0 {
            return store.compactAxisLabel(income)
        }
        return nil
    }

    private func accessibilityLabel(
        date: Date,
        expense: Double,
        income: Double,
        count: Int,
        isToday: Bool
    ) -> String {
        let day = date.formatted(.dateTime.weekday(.wide).month(.wide).day())
        let prefix = isToday ? "Today, \(day)" : day

        guard count > 0 else {
            return "\(prefix), no transactions"
        }

        var parts = [prefix]
        if expense > 0 {
            parts.append("spent \(store.compactAxisLabel(expense))")
        }
        if !store.showSpendingOnly, income > 0 {
            parts.append("earned \(store.compactAxisLabel(income))")
        }
        parts.append(count == 1 ? "1 transaction" : "\(count) transactions")
        return parts.joined(separator: ", ")
    }
}

#Preview {
    InsightView()
        .environment(TransactionStore())
        .environment(AppTabRouter())
        .preferredColorScheme(.light)
}
