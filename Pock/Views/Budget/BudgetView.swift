//
//  BudgetView.swift
//  Pock
//

import SwiftUI

enum BudgetListFilter: String, CaseIterable, Identifiable {
    case all
    case over

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: "All"
        case .over: "Over"
        }
    }
}

struct BudgetView: View {
    @Environment(TransactionStore.self) private var store
    @Environment(\.proStore) private var proStore
    @Environment(AppTabRouter.self) private var tabs
    @Environment(\.colorScheme) private var colorScheme

    @State private var hubPeriod: BudgetPeriod = .monthly
    @State private var selectedPeriodDate: Date = .now
    @State private var listFilter: BudgetListFilter = .all
    @State private var showAddBudget = false
    @State private var showBulkSet = false
    @State private var showManageBudgets = false
    @State private var addPrefill: SpendCategory?
    @State private var envelopePendingRemove: BudgetEnvelope?
    @State private var showRemoveConfirm = false
    @State private var showUpgrade = false
    @State private var didSetInitialPeriod = false

    private var calendar: Calendar { .current }

    private var envelopes: [BudgetEnvelope] {
        store.budgetEnvelopes(for: hubPeriod, around: selectedPeriodDate, calendar: calendar)
    }

    private var displayedEnvelopes: [BudgetEnvelope] {
        switch listFilter {
        case .all: envelopes
        case .over: envelopes.filter(\.isOver)
        }
    }

    private var unbudgeted: [(SpendCategory, Double)] {
        store.unbudgetedSpending(for: hubPeriod, around: selectedPeriodDate, calendar: calendar)
    }

    private var totalLimit: Double { store.totalBudgetLimit(for: hubPeriod) }
    private var totalSpent: Double {
        store.totalBudgetSpent(for: hubPeriod, around: selectedPeriodDate, calendar: calendar)
    }
    private var remaining: Double { totalLimit - totalSpent }
    private var overallProgress: Double {
        guard totalLimit > 0 else { return 0 }
        return totalSpent / totalLimit
    }

    var body: some View {
        Group {
            if store.budgetLimits.isEmpty {
                VStack(spacing: 0) {
                    if store.isPersistenceSuspended {
                        StorageRecoveryBanner {
                            tabs.showStorageRecovery = true
                        }
                        .padding(.horizontal, AppLayout.screen)
                        .padding(.top, AppLayout.pageContentTop)
                        .appReadableWidth()
                    }

                    FullPageEmptyState(
                        icon: .adjustments,
                        illustration: .budget,
                        title: "No budgets yet",
                        actionTitle: "Set budgets",
                        action: { showBulkSet = true },
                        fillsBackground: false
                    )
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(AppTheme.background.ignoresSafeArea())
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        if store.isPersistenceSuspended {
                            StorageRecoveryBanner {
                                tabs.showStorageRecovery = true
                            }
                        }
                        FreeLimitBanner(
                            limit: .budgets,
                            used: store.budgetLimits.count,
                            demo: store.isDemoMode
                        ) {
                            showUpgrade = true
                        }
                        summaryCard
                        listSection
                        if listFilter == .all, !unbudgeted.isEmpty {
                            unbudgetedSection
                        }
                    }
                    .padding(.horizontal, AppLayout.screen)
                    .padding(.top, AppLayout.pageContentTop)
                    .padding(.bottom, AppLayout.screenBottom)
                    .appReadableWidth()
                }
                .background(AppTheme.background.ignoresSafeArea())
            }
        }
        .navigationTitle("Budget")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbarBackground(AppTheme.background, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(colorScheme, for: .navigationBar)
        .hidesSystemTabBar()
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                manageBudgetsButton
            }
        }
        .navigationDestination(isPresented: $showManageBudgets) {
            ManageBudgetsView()
        }
        .onAppear(perform: configureInitialPeriodIfNeeded)
        .onChange(of: hubPeriod) { _, _ in
            selectedPeriodDate = .now
            listFilter = .all
        }
        .sensoryFeedback(.selection, trigger: selectedPeriodDate)
        .sensoryFeedback(.selection, trigger: listFilter)
        .sensoryFeedback(.selection, trigger: hubPeriod)
        .sheet(isPresented: $showAddBudget) {
            EditCategoryBudgetView(category: addPrefill)
                .onDisappear { addPrefill = nil }
        }
        .sheet(isPresented: $showBulkSet) {
            SetBudgetsBulkView()
        }
        .upgradeProSheet($showUpgrade)
        .deleteConfirmSheet(
            "Remove this budget?",
            isPresented: $showRemoveConfirm,
            message: envelopePendingRemove.map { item -> LocalizedStringKey in
                "Clears the \(item.category.title) limit."
            },
            confirmTitle: "Remove"
        ) {
            removePendingEnvelope()
        }
    }

    private var manageBudgetsButton: some View {
        Button {
            if store.budgetLimits.isEmpty {
                showBulkSet = true
            } else {
                showManageBudgets = true
            }
        } label: {
            AppIcon(store.budgetLimits.isEmpty ? .plus : .adjustments)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(AppTheme.textSecondary)
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(store.budgetLimits.isEmpty ? "Set budgets" : "Manage budgets")
        .accessibilityHint("Add or edit category limits")
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            AppSegmentedPicker(
                options: Array(BudgetPeriod.allCases),
                selection: $hubPeriod,
                title: { $0.title },
                tint: proStore.headerStyle.themeTint,
                label: "Budget period"
            )

            AppMonthNavigator(
                selectedMonth: $selectedPeriodDate,
                calendar: calendar,
                period: AppNavigatorPeriod(hubPeriod)
            )

            if totalLimit > 0 {
                remainingHero
                budgetMeter
            } else {
                Text(emptyPeriodMessage)
                    .font(.app(size: AppType.subhead, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .appInsightSurface()
        .accessibilityElement(children: .combine)
        .accessibilityLabel(summaryAccessibilityLabel)
    }

    private var remainingHero: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(remainingCaption)
                .font(.app(size: AppType.footnote, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)

            Text(store.display(abs(remaining)))
                .font(.app(size: AppType.display, weight: .bold, design: .rounded))
                .foregroundStyle(remaining < 0 ? AppTheme.expense : AppTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText())
                .frame(maxWidth: .infinity, alignment: .leading)
                .privacySensitive()

            if let overviewCaption {
                Text(overviewCaption)
                    .font(.app(size: AppType.footnote, weight: .medium))
                    .foregroundStyle(remaining < 0 ? AppTheme.expense : AppTheme.textSecondary)
            }
        }
    }

    private var budgetMeter: some View {
        VStack(alignment: .leading, spacing: 8) {
            ProgressTrack(
                progress: overallProgress,
                color: remaining < 0 ? AppTheme.expense : overallBarColor
            )

            HStack {
                Text("\(store.display(totalSpent)) of \(store.display(totalLimit))")
                    .foregroundStyle(AppTheme.textSecondary)
                Spacer(minLength: 0)
                Text(percentLabel)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            .font(.app(size: AppType.caption, weight: .medium, design: .rounded))
            .contentTransition(.numericText())
            .privacySensitive()
        }
    }

    private var remainingCaption: String {
        if store.budgetLimits.isEmpty { return "Set a limit" }
        return remaining >= 0 ? "Budget left" : "Over budget"
    }

    private var emptyPeriodMessage: String {
        hubPeriod == .weekly
            ? "No weekly budgets yet."
            : "No monthly budgets yet."
    }

    private var percentLabel: String {
        if remaining < 0 {
            return "\(Int((overallProgress * 100).rounded()))% spent"
        }
        let percentLeft = max(100 - Int((overallProgress * 100).rounded()), 0)
        return "\(percentLeft)% left"
    }

    private var summaryAccessibilityLabel: String {
        if totalLimit <= 0 {
            return emptyPeriodMessage
        }
        if remaining < 0 {
            return "\(remainingCaption) \(store.format(abs(remaining))), \(store.format(totalSpent)) of \(store.format(totalLimit)) spent"
        }
        return "\(remainingCaption) \(store.format(remaining)), \(percentLabel)"
    }

    private var overallBarColor: Color {
        if remaining < 0 { return AppTheme.expense }
        if overallProgress >= 0.8 { return AppTheme.caution }
        return AppTheme.accent
    }

    private var overviewCaption: String? {
        if isCurrentPeriod {
            return paceCaption
        }
        guard totalLimit > 0 else { return nil }
        return remaining < 0
            ? "Finished over budget."
            : "Finished with \(store.display(remaining)) left."
    }

    private var isCurrentPeriod: Bool {
        calendar.isDate(selectedPeriodDate, equalTo: .now, toGranularity: hubPeriod.calendarComponent)
    }

    private var paceCaption: String? {
        guard remaining > 0, totalLimit > 0 else { return nil }
        let perDay = hubPeriod.pace(around: selectedPeriodDate, calendar: calendar).dailySafe(remaining: remaining)
        return L10n.string("\(store.display(perDay))/day")
    }

    private var listSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Categories")
                    .font(.app(size: AppType.title, weight: .bold))
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer(minLength: 8)
                filterPicker
            }

            if displayedEnvelopes.isEmpty {
                emptyCard(emptyListMessage)
            } else {
                VStack(spacing: 0) {
                    ForEach(displayedEnvelopes) { envelope in
                        NavigationLink {
                            BudgetCategoryDetailView(
                                category: envelope.category,
                                periodDate: selectedPeriodDate,
                                period: envelope.period
                            )
                        } label: {
                            BudgetCategoryRow(
                                envelope: envelope,
                                spentText: store.display(envelope.spent),
                                limitText: store.display(envelope.limit),
                                remainingText: envelope.isOver
                                    ? "Over by \(store.display(abs(envelope.remaining)))"
                                    : store.display(envelope.remaining)
                            )
                        }
                        .buttonStyle(.plain)
                        .appRowSeparator(visible: !displayedEnvelopes.isLast(envelope), inset: 56)
                        .contextMenu {
                            Button {
                                addPrefill = envelope.category
                                showAddBudget = true
                            } label: {
                                Label { Text("Edit limit") } icon: { AppIcon(.pencil) }
                            }
                            Button(role: .destructive) {
                                requestRemove(envelope)
                            } label: {
                                Label { Text("Remove") } icon: { AppIcon(.trash) }
                            }
                        }
                    }
                }
                .appOutlined()
            }
        }
    }

    private var emptyListMessage: String {
        if listFilter == .over {
            return "Nothing over budget."
        }
        return emptyPeriodMessage
    }

    private var filterPicker: some View {
        AppSegmentedPicker(
            options: Array(BudgetListFilter.allCases),
            selection: $listFilter,
            title: { $0.title },
            tint: proStore.headerStyle.themeTint,
            label: "Budget filter"
        )
        .frame(width: 140)
    }

    private var unbudgetedSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Not budgeted")
                .font(.app(size: AppType.title, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)

            VStack(spacing: 0) {
                ForEach(unbudgeted, id: \.0) { item in
                    Button {
                        requestNewBudget(category: item.0)
                    } label: {
                        HStack(spacing: AppLayout.rowIconSpacing) {
                            CategoryIcon(category: item.0, size: AppLayout.compactIcon)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.0.title)
                                    .font(.app(size: AppType.headline, weight: .semibold))
                                    .foregroundStyle(AppTheme.textPrimary)
                                Text(hubPeriod == .weekly ? "Spent this week" : "Spent this month")
                                    .font(.app(size: AppType.caption, weight: .medium))
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                            Spacer(minLength: 8)
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(store.display(item.1))
                                    .font(.app(size: 14, weight: .semibold, design: .rounded))
                                    .foregroundStyle(AppTheme.textPrimary)
                                Text("Set limit")
                                    .font(.app(size: AppType.caption, weight: .semibold))
                                    .foregroundStyle(AppTheme.accent)
                            }
                        }
                        .appRow()
                    }
                    .buttonStyle(.plain)
                    .appRowSeparator(visible: item.0 != unbudgeted.last?.0, inset: 56)
                    .accessibilityLabel("\(item.0.title), \(store.display(item.1)) spent, set a limit")
                }
            }
            .appOutlined()
        }
    }

    private func emptyCard(_ message: String) -> some View {
        FullPageEmptyState(
            title: message,
            fillsBackground: false,
            placement: .section
        )
    }

    private func configureInitialPeriodIfNeeded() {
        guard !didSetInitialPeriod else { return }
        didSetInitialPeriod = true
        if store.hasBudgets(for: .weekly), !store.hasBudgets(for: .monthly) {
            hubPeriod = .weekly
        } else {
            hubPeriod = .monthly
        }
    }

    private func requestNewBudget(category: SpendCategory? = nil) {
        guard proStore.allows(.budgets, used: store.budgetLimits.count, demo: store.isDemoMode) else {
            showUpgrade = true
            return
        }
        addPrefill = category
        showAddBudget = true
    }

    private func requestRemove(_ envelope: BudgetEnvelope) {
        envelopePendingRemove = envelope
        showRemoveConfirm = true
    }

    private func removePendingEnvelope() {
        guard let envelope = envelopePendingRemove else { return }
        store.clearBudget(for: envelope.category)
        envelopePendingRemove = nil
    }
}

#Preview {
    NavigationStack {
        BudgetView()
    }
    .environment(TransactionStore())
    .environment(AppTabRouter())
    .preferredColorScheme(.light)
}
