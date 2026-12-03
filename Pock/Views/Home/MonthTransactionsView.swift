//
//  MonthTransactionsView.swift
//  Pock
//

import SwiftUI

struct MonthTransactionsView: View {
    @Environment(TransactionStore.self) private var store
    @Environment(AppTabRouter.self) private var tabs
    @Environment(\.colorScheme) private var colorScheme

    private static let daysPerPage = 7

    @State private var selectedMonth: Date = .now
    @State private var datePeriod: HistoryDatePeriod = .monthly
    @State private var customDateRange: HistoryDateRange?
    @State private var typeFilter: Set<TransactionType> = []
    @State private var categoryFilter: Set<SpendCategory> = []
    @State private var loadedWeekCount = 1
    @State private var showAddTransaction = false
    @State private var showFilters = false
    @State private var transactionPendingDelete: Transaction?
    @State private var showDeleteConfirm = false

    private var calendar: Calendar { .current }

    private var navigatorPeriod: AppNavigatorPeriod {
        datePeriod.navigatorPeriod ?? .monthly
    }

    private var monthInterval: DateInterval {
        calendar.dateInterval(of: .month, for: selectedMonth)
            ?? DateInterval(start: calendar.startOfDay(for: selectedMonth), duration: 86_400)
    }

    private var activeInterval: DateInterval {
        if datePeriod == .custom, let customDateRange {
            return customDateRange.interval(calendar: calendar)
        }
        return navigatorPeriod.interval(containing: selectedMonth, calendar: calendar)
    }

    private var hasActiveFilters: Bool {
        datePeriod != .monthly || !typeFilter.isEmpty || !categoryFilter.isEmpty
    }

    private var suggestedDateRange: HistoryDateRange {
        let interval = activeInterval
        let start = interval.start
        let periodEnd = calendar.date(byAdding: .day, value: -1, to: interval.end) ?? interval.start
        let today = calendar.startOfDay(for: .now)
        let end = today < periodEnd ? min(today, periodEnd) : periodEnd
        return HistoryDateRange(start: start, end: max(start, end))
    }

    private var periodIncome: Double {
        store.totalIncome(in: activeInterval)
    }

    private var periodExpense: Double {
        store.totalExpense(in: activeInterval)
    }

    private var periodTransactions: [Transaction] {
        store.transactions(in: activeInterval)
    }

    private var filteredTransactions: [Transaction] {
        periodTransactions
            .filter { transaction in
                if !typeFilter.isEmpty, !typeFilter.contains(transaction.type) {
                    return false
                }
                if !categoryFilter.isEmpty, !categoryFilter.contains(transaction.category) {
                    return false
                }
                return true
            }
            .sorted { $0.date > $1.date }
    }

    private var filteredDayGroups: [TransactionDayGroup] {
        filteredTransactions.groupedByDay(calendar: calendar)
    }

    private var visibleDayLimit: Int {
        loadedWeekCount * Self.daysPerPage
    }

    private var displayedTransactions: [Transaction] {
        filteredDayGroups
            .prefix(visibleDayLimit)
            .flatMap(\.transactions)
    }

    private var canLoadMore: Bool {
        filteredDayGroups.count > visibleDayLimit
    }

    private var addDate: Date {
        if datePeriod == .custom, let range = customDateRange?.normalized(calendar: calendar) {
            let today = calendar.startOfDay(for: .now)
            if today >= range.start, today <= range.end { return .now }
            let exclusiveEnd = calendar.date(byAdding: .day, value: 1, to: range.end) ?? range.end
            return calendar.date(byAdding: .second, value: -1, to: exclusiveEnd) ?? range.end
        }
        let interval = activeInterval
        if calendar.dateInterval(of: .day, for: .now).map({ interval.contains($0.start) }) == true {
            return .now
        }
        return calendar.date(byAdding: .second, value: -1, to: interval.end) ?? selectedMonth
    }

    private var categoryOptions: [SpendCategory] {
        categories(for: typeFilter)
    }

    private var activeFilterCount: Int {
        (datePeriod != .monthly ? 1 : 0)
            + (!typeFilter.isEmpty ? 1 : 0)
            + (!categoryFilter.isEmpty ? 1 : 0)
    }

    private var dateChipTitle: String {
        switch datePeriod {
        case .weekly, .biWeekly, .monthly:
            return datePeriod.title
        case .custom:
            return customDateRange?.compactLabel(calendar: calendar) ?? datePeriod.title
        }
    }

    private var typeChipTitle: String {
        if typeFilter.count == 1, let type = typeFilter.first {
            return type.title
        }
        return "\(typeFilter.count) types"
    }

    private var categoryChipTitle: String {
        if categoryFilter.count == 1, let category = categoryFilter.first {
            return category.title
        }
        return "\(categoryFilter.count) categories"
    }

    private var periodNet: Double {
        periodIncome - periodExpense
    }

    private var periodCountLabel: String {
        let count = periodTransactions.count
        return "\(count) transaction\(count == 1 ? "" : "s")"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppLayout.section) {
                    if store.isPersistenceSuspended {
                        StorageRecoveryBanner {
                            tabs.showStorageRecovery = true
                        }
                    }

                    if !periodTransactions.isEmpty {
                        periodTotals
                    }

                    if !periodTransactions.isEmpty || hasActiveFilters {
                        filterBar
                    }

                    if periodTransactions.isEmpty {
                        emptyState
                    } else if filteredTransactions.isEmpty {
                        FullPageEmptyState(
                            illustration: .transactions,
                            title: "No matching transactions",
                            subtitle: "Try clearing filters or picking a different range.",
                            actionTitle: "Clear filters",
                            action: clearAllFilters,
                            fillsBackground: false,
                            placement: .scroll
                        )
                    } else {
                        listSection
                    }
                }
                .padding(.horizontal, AppLayout.screen)
                .padding(.top, AppLayout.pageContentTop)
                .padding(.bottom, AppLayout.screenBottom)
                .appReadableWidth()
            }
            .background(AppTheme.background.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.visible, for: .navigationBar)
            .toolbarBackground(AppTheme.background, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(colorScheme, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    if datePeriod == .custom, let range = customDateRange {
                        customRangeTitle(range)
                    } else {
                        AppMonthNavigator(
                            selectedMonth: $selectedMonth,
                            calendar: calendar,
                            style: .toolbar,
                            period: navigatorPeriod
                        )
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        SearchTransactionsView()
                    } label: {
                        AppIcon(.search)
                    }
                    .tint(AppTheme.textPrimary)
                    .accessibilityLabel("Search transactions")
                }
            }
            .sensoryFeedback(.selection, trigger: selectedMonth)
            .sensoryFeedback(.selection, trigger: datePeriod)
            .sensoryFeedback(.selection, trigger: customDateRange)
            .sensoryFeedback(.selection, trigger: typeFilter)
            .sensoryFeedback(.selection, trigger: categoryFilter)
            .onChange(of: selectedMonth) { _, _ in
                loadedWeekCount = 1
                // Period pager is hidden while a custom range is active; skip clearing
                // type/category when we only sync selectedMonth from that range.
                guard datePeriod != .custom else { return }
                typeFilter = []
                categoryFilter = []
            }
            .onChange(of: datePeriod) { _, _ in
                loadedWeekCount = 1
            }
            .onChange(of: customDateRange) { _, range in
                loadedWeekCount = 1
                guard let range else { return }
                let anchor = range.normalized(calendar: calendar).end
                if !calendar.isDate(selectedMonth, equalTo: anchor, toGranularity: .month) {
                    selectedMonth = anchor
                }
            }
            .onChange(of: typeFilter) { _, newValue in
                loadedWeekCount = 1
                if !newValue.isEmpty {
                    let allowed = Set(categoryOptions)
                    categoryFilter = categoryFilter.filter { allowed.contains($0) }
                }
            }
            .onChange(of: categoryFilter) { _, _ in
                loadedWeekCount = 1
            }
            .fullScreenCover(isPresented: $showAddTransaction) {
                AddTransactionView(initialDate: addDate)
            }
            .sheet(isPresented: $showFilters) {
                HistoryFiltersSheet(
                    period: $datePeriod,
                    customRange: $customDateRange,
                    typeFilter: $typeFilter,
                    categoryFilter: $categoryFilter,
                    suggestedRange: suggestedDateRange,
                    categoryOptions: categories(for:)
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
        }
    }

    private func customRangeTitle(_ range: HistoryDateRange) -> some View {
        VStack(spacing: 1) {
            Text(range.compactLabel(calendar: calendar))
                .font(.app(size: AppType.footnote, weight: .semibold))
                .foregroundStyle(AppTheme.textPrimary)
            Text("Custom range")
                .font(.app(size: 11, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(range.detailLabel(calendar: calendar))
    }

    /// Period cashflow card — calm outlined surface, not an insight ring.
    private var periodTotals: some View {
        let spendingOnly = store.showSpendingOnly

        return VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(spendingOnly ? "Spent · \(periodCountLabel)" : "Net · \(periodCountLabel)")
                    .font(.app(size: AppType.caption, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
                if spendingOnly {
                    Text(store.display(periodExpense))
                        .font(.app(size: AppType.display, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.expense)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .contentTransition(.numericText())
                        .privacySensitive()
                } else {
                    Text(store.display(periodNet, signed: true))
                        .font(.app(size: AppType.display, weight: .bold, design: .rounded))
                        .foregroundStyle(periodNet >= 0 ? AppTheme.income : AppTheme.expense)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .contentTransition(.numericText())
                        .privacySensitive()
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(
                spendingOnly
                    ? "Spent \(store.format(periodExpense)), \(periodCountLabel)"
                    : "Net \(store.format(periodNet, signed: true)), \(periodCountLabel)"
            )

            if !spendingOnly {
                HStack(alignment: .top, spacing: 16) {
                    periodTotal(
                        type: .income,
                        amount: periodIncome
                    )
                    periodTotal(
                        type: .expense,
                        amount: periodExpense
                    )
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
    }

    private func periodTotal(type: TransactionType, amount: Double) -> some View {
        let tint = type == .income ? AppTheme.income : AppTheme.expense

        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                TypeIcon(type: type, size: 16)
                Text(type.title)
                    .font(.app(size: AppType.caption, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
            }
            Text(store.display(amount))
                .font(.app(size: AppType.amount, weight: .semibold, design: .rounded))
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .contentTransition(.numericText())
                .privacySensitive()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(type.title) \(store.format(amount))")
    }

    private var filterBar: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                filterButton
                    .frame(maxWidth: .infinity)

                if hasActiveFilters {
                    Button {
                        clearAllFilters()
                    } label: {
                        Text("Clear all")
                            .font(.app(size: AppType.footnote, weight: .semibold))
                            .foregroundStyle(AppTheme.accent)
                    }
                    .buttonStyle(.plain)
                }
            }

            if hasActiveFilters {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        if datePeriod != .monthly {
                            HistoryActiveFilterChip(
                                title: dateChipTitle,
                                onTap: { showFilters = true },
                                onClear: clearDateFilter
                            )
                        }
                        if !typeFilter.isEmpty {
                            HistoryActiveFilterChip(
                                title: typeChipTitle,
                                onTap: { showFilters = true },
                                onClear: { typeFilter = [] }
                            )
                        }
                        if !categoryFilter.isEmpty {
                            HistoryActiveFilterChip(
                                title: categoryChipTitle,
                                onTap: { showFilters = true },
                                onClear: { categoryFilter = [] }
                            )
                        }
                    }
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel("Active filters")
            }
        }
    }

    private var filterButton: some View {
        Button {
            showFilters = true
        } label: {
            HStack(spacing: 8) {
                AppIcon(.adjustments, size: 16)
                    .foregroundStyle(hasActiveFilters ? AppTheme.accent : AppTheme.textSecondary)

                Text("Filter")
                    .font(.app(size: AppType.footnote, weight: .semibold))
                    .foregroundStyle(hasActiveFilters ? AppTheme.textPrimary : AppTheme.textSecondary)

                if activeFilterCount > 0 {
                    Text("\(activeFilterCount)")
                        .font(.app(size: AppType.caption, weight: .bold))
                        .foregroundStyle(AppTheme.onAccent)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(AppTheme.accent, in: Capsule())
                }

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary)
            }
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity)
            .frame(height: 40)
            .background(AppTheme.inset, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(
                        hasActiveFilters ? AppTheme.accent.opacity(0.55) : AppTheme.divider.opacity(0.7),
                        lineWidth: 1
                    )
            }
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Filter")
        .accessibilityValue(
            activeFilterCount == 0
                ? "No filters"
                : "\(activeFilterCount) active"
        )
    }

    private func categories(for types: Set<TransactionType>) -> [SpendCategory] {
        let resolved: [TransactionType] = types.isEmpty
            ? Array(TransactionType.allCases)
            : TransactionType.allCases.filter { types.contains($0) }

        var seen = Set<SpendCategory>()
        var ordered: [SpendCategory] = []
        for type in resolved {
            for category in SpendCategory.defaults(for: type) where seen.insert(category).inserted {
                ordered.append(category)
            }
        }
        return ordered
    }

    private func clearDateFilter() {
        datePeriod = .monthly
        customDateRange = nil
    }

    private func clearAllFilters() {
        clearDateFilter()
        typeFilter = []
        categoryFilter = []
    }

    private var listSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            GroupedTransactionList(
                transactions: displayedTransactions,
                onDelete: requestDelete
            )

            if canLoadMore {
                Color.clear
                    .frame(height: 1)
                    .onAppear(perform: loadMore)
                    .accessibilityHidden(true)
            }
        }
    }

    private var emptyTitle: String {
        if store.transactions.isEmpty { return "No transactions yet" }
        switch datePeriod {
        case .weekly: return "No transactions this week"
        case .biWeekly: return "No transactions in this bi-week"
        case .monthly: return "No transactions this month"
        case .custom: return "No transactions in this range"
        }
    }

    private var emptyState: some View {
        FullPageEmptyState(
            illustration: .transactions,
            title: emptyTitle,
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

    private func loadMore() {
        guard canLoadMore else { return }
        loadedWeekCount += 1
    }
}

#Preview {
    MonthTransactionsView()
        .environment(TransactionStore())
        .environment(AppTabRouter())
        .preferredColorScheme(.light)
}
