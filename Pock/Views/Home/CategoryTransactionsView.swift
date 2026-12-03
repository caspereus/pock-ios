//
//  CategoryTransactionsView.swift
//  Pock
//

import SwiftUI
import Charts

struct CategoryTransactionsView: View {
    @Environment(TransactionStore.self) private var store

    let type: TransactionType
    let category: SpendCategory
    let interval: DateInterval
    let periodLabel: String
    var tripID: UUID? = nil

    @State private var showAddTransaction = false
    @State private var transactionPendingDelete: Transaction?
    @State private var showDeleteConfirm = false
    @State private var selectedChartPeriod: CategoryChartPeriod = .oneMonth
    @State private var selectedChartDate: Date?

    private var calendar: Calendar { .current }

    init(type: TransactionType, category: SpendCategory, month: Date) {
        let calendar = Calendar.current
        self.type = type
        self.category = category
        self.interval = calendar.dateInterval(of: .month, for: month)
            ?? DateInterval(start: calendar.startOfDay(for: month), duration: 86_400)
        self.periodLabel = calendar.isDate(month, equalTo: .now, toGranularity: .month)
            ? "this month"
            : month.formatted(.dateTime.month(.wide).year())
    }

    init(
        type: TransactionType,
        category: SpendCategory,
        interval: DateInterval,
        periodLabel: String,
        tripID: UUID? = nil
    ) {
        self.type = type
        self.category = category
        self.interval = interval
        self.periodLabel = periodLabel
        self.tripID = tripID
    }

    private var transactions: [Transaction] {
        store.transactions(in: interval, tripID: tripID)
            .filter { $0.matches(type) && $0.category == category }
            .sorted { $0.date > $1.date }
    }

    private var total: Double {
        transactions.reduce(0) { $0 + $1.amount }
    }

    private var addDate: Date {
        let now = Date.now
        if now >= interval.start && now < interval.end { return now }
        return calendar.date(byAdding: .second, value: -1, to: interval.end) ?? interval.start
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppLayout.section) {
                header
                spendingChart

                if transactions.isEmpty {
                    emptyState
                } else {
                    transactionList
                }
            }
            .padding(.horizontal, AppLayout.screen)
            .padding(.top, AppLayout.screenTop)
            .padding(.bottom, AppLayout.screenBottom)
            .appReadableWidth()
        }
        .background(AppTheme.background.ignoresSafeArea())
        .navigationTitle(category.title)
        .navigationBarTitleDisplayMode(.inline)
        .hidesSystemTabBar()
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showAddTransaction = true
                } label: {
                    Label { Text("Add") } icon: { AppIcon(.plus) }
                }
                .tint(AppTheme.textPrimary)
                .accessibilityLabel("Add \(category.title.lowercased()) \(type.title.lowercased())")
            }
        }
        .fullScreenCover(isPresented: $showAddTransaction) {
            AddTransactionView(
                initialType: type,
                initialDate: addDate,
                initialCategory: category
            )
        }
        .deleteConfirmSheet(
            "Delete this transaction?",
            isPresented: $showDeleteConfirm,
            message: transactionPendingDelete.map {
                removedItemMessage(title: $0.title, amount: store.display($0.amount))
            }
        ) {
            deletePendingTransaction()
        }
        .onChange(of: selectedChartPeriod) { _, _ in
            selectedChartDate = nil
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 7) {
                Text(spendingTitle)
                    .font(.app(size: 18, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)

                Text(store.display(total))
                    .font(.app(size: 38, weight: .bold, design: .rounded))
                    .foregroundStyle(type == .income ? AppTheme.income : category.color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .contentTransition(.numericText())

                Text(comparisonCaption)
                    .font(.app(size: 15, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
                    .lineLimit(2)
            }

            Spacer(minLength: 8)

            // Full-color category assets (same as transaction detail) — solid
            // category.color behind them washes the glyph out (e.g. orange bag on orange).
            CategoryIcon(category: category, size: 48)
                .padding(12)
                .background(category.color.opacity(0.14), in: Circle())
        }
        .padding(.vertical, 10)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(category.title), \(store.format(total)), \(comparisonCaption)")
    }

    private var spendingTitle: String {
        if calendar.isDate(interval.start, equalTo: interval.end.addingTimeInterval(-1), toGranularity: .month) {
            return "Spent in \(interval.start.formatted(.dateTime.month(.wide)))"
        }
        return "Spent \(periodLabel.lowercased())"
    }

    private var comparisonCaption: String {
        let previousTotal = store.transactions(in: previousInterval, tripID: tripID)
            .filter { $0.matches(type) && $0.category == category }
            .reduce(0) { $0 + $1.amount }

        guard previousTotal > 0 else { return "No data from last period" }
        let difference = total - previousTotal
        if abs(difference) < 0.01 { return "No change from last period" }
        return "\(store.display(abs(difference))) \(difference > 0 ? "more" : "less") than last period"
    }

    private var previousInterval: DateInterval {
        if calendar.isDate(interval.start, equalTo: interval.end.addingTimeInterval(-1), toGranularity: .month),
           let previousMonth = calendar.date(byAdding: .month, value: -1, to: interval.start),
           let monthInterval = calendar.dateInterval(of: .month, for: previousMonth) {
            return monthInterval
        }

        let duration = interval.duration
        return DateInterval(
            start: interval.start.addingTimeInterval(-duration),
            end: interval.start
        )
    }

    private var spendingChart: some View {
        CategorySpendingChart(
            type: type,
            category: category,
            anchorInterval: interval,
            tripID: tripID,
            selectedPeriod: $selectedChartPeriod,
            selectedDate: $selectedChartDate
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(category.title) \(type.title.lowercased()) history")
    }

    private var transactionList: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Transactions")
                .font(.app(size: AppType.title, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)

            GroupedTransactionList(
                transactions: transactions,
                onDelete: requestDelete,
                subtitleStyle: .account,
                showsCategoryIcon: false,
                showsDayNetWhenSingle: false
            )
        }
    }

    private var emptyState: some View {
        FullPageEmptyState(
            illustration: .transactions,
            title: "No \(category.title.lowercased()) \(type.title.lowercased())",
            subtitle: "Nothing logged for \(periodLabel).",
            actionTitle: "Add a transaction",
            action: { showAddTransaction = true },
            fillsBackground: false,
            placement: .scroll
        )
    }

    private func requestDelete(_ transaction: Transaction) {
        transactionPendingDelete = transaction
        showDeleteConfirm = true
    }

    private func deletePendingTransaction() {
        guard let transaction = transactionPendingDelete else { return }
        withAnimation(.snappy(duration: 0.28)) {
            store.delete(transaction)
        }
        transactionPendingDelete = nil
    }
}

private enum CategoryChartPeriod: String, CaseIterable, Identifiable {
    case oneWeek
    case oneMonth
    case threeMonths
    case sixMonths
    case oneYear

    var id: String { rawValue }

    var title: String {
        switch self {
        case .oneWeek: "1w"
        case .oneMonth: "1m"
        case .threeMonths: "3m"
        case .sixMonths: "6m"
        case .oneYear: "1y"
        }
    }

    var accessibilityTitle: String {
        switch self {
        case .oneWeek: "One week"
        case .oneMonth: "One month"
        case .threeMonths: "Three months"
        case .sixMonths: "Six months"
        case .oneYear: "One year"
        }
    }

    func interval(endingIn anchor: DateInterval, calendar: Calendar) -> DateInterval {
        let anchorMonth = calendar.dateInterval(of: .month, for: anchor.end.addingTimeInterval(-1))
            ?? anchor
        let monthEnd = calendar.date(byAdding: .second, value: -1, to: anchorMonth.end)
            ?? anchorMonth.end
        let endDay = min(calendar.startOfDay(for: .now), calendar.startOfDay(for: monthEnd))
        let visibleEnd = endDay >= anchorMonth.start ? endDay : calendar.startOfDay(for: monthEnd)

        switch self {
        case .oneWeek:
            let start = calendar.date(byAdding: .day, value: -6, to: visibleEnd) ?? anchorMonth.start
            return DateInterval(start: calendar.startOfDay(for: start), end: nextDay(after: visibleEnd, calendar: calendar))
        case .oneMonth:
            return anchorMonth
        case .threeMonths:
            return monthInterval(offset: -2, end: anchorMonth, calendar: calendar)
        case .sixMonths:
            return monthInterval(offset: -5, end: anchorMonth, calendar: calendar)
        case .oneYear:
            return monthInterval(offset: -11, end: anchorMonth, calendar: calendar)
        }
    }

    private func monthInterval(offset: Int, end: DateInterval, calendar: Calendar) -> DateInterval {
        let start = calendar.date(byAdding: .month, value: offset, to: end.start) ?? end.start
        return DateInterval(start: calendar.startOfDay(for: start), end: end.end)
    }

    private func nextDay(after date: Date, calendar: Calendar) -> Date {
        calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: date)) ?? date
    }
}

private struct CategorySpendingChart: View {
    @Environment(TransactionStore.self) private var store
    @Environment(\.proStore) private var proStore

    let type: TransactionType
    let category: SpendCategory
    let anchorInterval: DateInterval
    let tripID: UUID?
    @Binding var selectedPeriod: CategoryChartPeriod
    @Binding var selectedDate: Date?

    private var calendar: Calendar { .current }

    private var interval: DateInterval {
        selectedPeriod.interval(endingIn: anchorInterval, calendar: calendar)
    }

    private var points: [AppChartPoint] {
        let start = calendar.startOfDay(for: interval.start)
        let intervalEnd = calendar.date(byAdding: .second, value: -1, to: interval.end) ?? interval.end
        let latestDay = min(calendar.startOfDay(for: .now), calendar.startOfDay(for: intervalEnd))
        let end = latestDay >= start ? latestDay : calendar.startOfDay(for: intervalEnd)
        let totals = Dictionary(
            grouping: store.transactions(in: interval, tripID: tripID).filter {
                $0.matches(type) && $0.category == category
            },
            by: { calendar.startOfDay(for: $0.date) }
        )

        var result: [AppChartPoint] = []
        var runningTotal = 0.0
        var day = start
        while day <= end {
            runningTotal += totals[day, default: []].reduce(0) { $0 + $1.amount }
            result.append(AppChartPoint(date: day, value: runningTotal))
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return result
    }

    private var lineColor: Color { category.color }

    private var displayedPoint: AppChartPoint? {
        guard !points.isEmpty else { return nil }
        if let selectedDate {
            return points.min { lhs, rhs in
                abs(lhs.date.timeIntervalSince(selectedDate)) < abs(rhs.date.timeIntervalSince(selectedDate))
            }
        }
        return points.last
    }

    private var yDomain: ClosedRange<Double> {
        AppChartStyle.paddedYDomain(
            values: points.map(\.value),
            baselineZero: true,
            padFraction: 0.12
        )
    }

    private var axisDates: [Date] {
        let start = interval.start
        let end = interval.end.addingTimeInterval(-1)
        guard end > start else { return [start] }

        let count = selectedPeriod == .oneMonth ? 7 : 5
        return (0..<count).map { index in
            let progress = Double(index) / Double(count - 1)
            return start.addingTimeInterval(end.timeIntervalSince(start) * progress)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(chartHeader)
                    .font(.app(size: AppType.title, weight: .bold))
                    .foregroundStyle(AppTheme.textPrimary)

                Spacer(minLength: 8)

                if let displayedPoint {
                    Text(store.display(displayedPoint.value))
                        .font(.app(size: AppType.footnote, weight: .semibold, design: .rounded))
                        .foregroundStyle(AppTheme.textSecondary)
                        .contentTransition(.numericText())
                }
            }

            AppTimeSeriesChart(
                points: points,
                lineColor: lineColor,
                selectedDate: selectedDate,
                showsArea: true,
                showsEndpoint: true,
                interpolation: .catmullRom,
                xDomain: interval.start...interval.end,
                yDomain: yDomain,
                axisDates: axisDates,
                axisLabel: axisLabel(for:),
                onSelect: { selectedDate = $0 }
            )

            AppChartPeriodPicker(
                periods: Array(CategoryChartPeriod.allCases),
                selection: $selectedPeriod,
                title: { $0.title },
                accessibilityTitle: { $0.accessibilityTitle },
                tint: proStore.headerStyle.themeTint
            )
        }
        .padding(AppLayout.card)
        .appGrouped()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(chartAccessibilityLabel)
    }

    private var chartHeader: String {
        switch selectedPeriod {
        case .oneWeek: "Last 7 days"
        case .oneMonth: "This month"
        case .threeMonths: "Last 3 months"
        case .sixMonths: "Last 6 months"
        case .oneYear: "This year"
        }
    }

    private var chartAccessibilityLabel: String {
        guard let displayedPoint else { return "No chart data" }
        return "Actual spending, \(store.format(displayedPoint.value))"
    }

    private func axisLabel(for date: Date) -> String {
        if selectedPeriod == .oneMonth {
            return String(calendar.component(.day, from: date))
        }
        return date.formatted(.dateTime.month(.abbreviated).day())
    }
}

#Preview {
    NavigationStack {
        CategoryTransactionsView(type: .expense, category: .food, month: .now)
    }
    .environment(TransactionStore())
    .preferredColorScheme(.light)
}
