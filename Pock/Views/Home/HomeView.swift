//
//  HomeView.swift
//  Pock
//

import SwiftUI
import UIKit

struct HomeView: View {
    @Environment(TransactionStore.self) private var store
    @Environment(AppTabRouter.self) private var tabs
    @Environment(\.proStore) private var proStore

    @State private var selectedMonth: Date = .now
    @State private var transactionPendingDelete: Transaction?
    @State private var showDeleteConfirm = false
    @State private var showAddTransaction = false
    @State private var showScan = false
    @State private var showBudget = false
    @State private var showNotifications = false
    @State private var editingTransaction: Transaction?
    @State private var selectedTransaction: Transaction?
    @State private var showUpgrade = false
    @State private var openGoalID: UUID?
    @State private var openRecurringID: UUID?
    @State private var selectedBreakdown: TransactionType?
    @State private var showMonthComparison = false
    @State private var activeRecap: MonthlyRecapData?
    @State private var recapDismissal = MonthlyRecapDismissal.shared
    @State private var scrollOffset: CGFloat = 0
    /// Window side insets; large leading/trailing means a vertical tab column (iPhone Duo).
    @State private var sideLeadingInset: CGFloat = 0
    @State private var sideTrailingInset: CGFloat = 0
    /// iOS 27.1+ vertical tab/status edge when the system presents bars beside content.
    @State private var verticalBarEdge: HorizontalEdge?

    private var calendar: Calendar { store.language.calendar }

    /// Positive when content has scrolled up; used for hero parallax.
    private var parallaxOffset: CGFloat { max(scrollOffset, 0) }

    private var showingProHeader: Bool {
        proStore.headerStyle != .standard
    }

    private var monthInterval: DateInterval {
        calendar.dateInterval(of: .month, for: selectedMonth)
            ?? DateInterval(start: calendar.startOfDay(for: selectedMonth), duration: 86_400)
    }

    private var monthBalance: Double {
        store.balance(in: monthInterval)
    }

    private var heroAmount: Double {
        store.showSpendingOnly ? monthExpense : monthBalance
    }

    private var previousMonthDate: Date {
        calendar.date(byAdding: .month, value: -1, to: selectedMonth) ?? selectedMonth
    }

    private var previousMonthInterval: DateInterval {
        calendar.dateInterval(of: .month, for: previousMonthDate)
            ?? DateInterval(start: calendar.startOfDay(for: previousMonthDate), duration: 86_400)
    }

    private var isCurrentMonth: Bool {
        calendar.isDate(selectedMonth, equalTo: .now, toGranularity: .month)
    }

    private var comparablePreviousInterval: DateInterval {
        let previous = previousMonthInterval
        guard isCurrentMonth else { return previous }
        let elapsed = max(Date.now.timeIntervalSince(monthInterval.start), 1)
        let end = min(previous.start.addingTimeInterval(elapsed), previous.end)
        return DateInterval(start: previous.start, end: end)
    }

    private var previousMonthName: String {
        previousMonthDate.formatted(.dateTime.month(.wide))
    }

    private var monthComparison: MonthComparisonInfo? {
        let spendingOnly = store.showSpendingOnly
        let current = spendingOnly ? monthExpense : monthBalance
        let previous = spendingOnly
            ? store.totalExpense(in: comparablePreviousInterval)
            : store.balance(in: comparablePreviousInterval)
        let hadActivity = !store.transactions(in: monthInterval).isEmpty
            || !store.transactions(in: comparablePreviousInterval).isEmpty
        guard hadActivity else { return nil }

        let shortName = previousMonthDate.formatted(.dateTime.month(.abbreviated))
        let delta = current - previous
        let vsNote = isCurrentMonth ? " the same days of" : ""
        let metricName = spendingOnly ? "Spending this month" : "Net this month"

        if abs(delta) < 0.5 {
            return MonthComparisonInfo(
                text: "Even vs \(shortName)",
                tint: AppTheme.headerMuted,
                icon: .equal,
                accessibilityLabel: "\(metricName) is the same as\(vsNote) \(previousMonthName)"
            )
        }

        let higher = delta > 0
        let text: String = spendingOnly
            ? "\(store.format(abs(delta))) \(higher ? "more" : "less") vs \(shortName)"
            : "\(store.format(delta, signed: true)) vs \(shortName)"
        let tint: Color = spendingOnly
            ? (higher ? AppTheme.headerExpense : AppTheme.headerIncome)
            : (higher ? AppTheme.headerIncome : AppTheme.headerExpense)
        let icon: AppIconName = higher ? .arrowUpRight : .arrowDownRight
        let accessibilityLabel =
            "\(metricName) is \(store.format(abs(delta))) \(higher ? "higher" : "lower") than\(vsNote) \(previousMonthName)"

        return MonthComparisonInfo(
            text: text,
            tint: tint,
            icon: icon,
            accessibilityLabel: accessibilityLabel
        )
    }

    var body: some View {
        NavigationStack {
            homeScrollContent
                .toolbar(.hidden, for: .navigationBar)
                .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
                .toolbarColorScheme(.dark, for: .navigationBar)
                .modifier(HomeNavigationDestinations(
                    selectedMonth: selectedMonth,
                    selectedBreakdown: $selectedBreakdown,
                    showMonthComparison: $showMonthComparison,
                    showNotifications: $showNotifications,
                    openGoalID: $openGoalID,
                    openRecurringID: $openRecurringID,
                    showBudget: $showBudget
                ))
                .modifier(HomeSheets(
                    showAddTransaction: $showAddTransaction,
                    editingTransaction: $editingTransaction,
                    selectedTransaction: $selectedTransaction,
                    showScan: $showScan,
                    showUpgrade: $showUpgrade
                ))
                .onAppear { consumeRoute() }
                .onChange(of: tabs.pendingRoute) { _, _ in
                    consumeRoute()
                }
                .fullScreenCover(item: $activeRecap) { recap in
                    MonthlyRecapStoryView(data: recap)
                        .environment(store)
                }
                .sensoryFeedback(.selection, trigger: proStore.isPro)
                .deleteConfirmSheet(
                    "Delete this transaction?",
                    isPresented: $showDeleteConfirm,
                    message: deleteConfirmMessage
                ) {
                    deletePendingTransaction()
                }
        }
    }

    private var deleteConfirmMessage: LocalizedStringKey? {
        guard let transaction = transactionPendingDelete else { return nil }
        return removedItemMessage(title: transaction.title, amount: store.display(transaction.amount))
    }

    private var homeScrollContent: some View {
        ScrollView {
            VStack(spacing: 0) {
                overviewHero
                contentSheet
            }
            .padding(.bottom, AppLayout.screenBottom)
            // Must sit inside ScrollView content so we can reach UIScrollView.
            .background {
                HomeScrollViewConfigurator { insets in
                    updateSideInsets(leading: insets.left, trailing: insets.right)
                }
            }
        }
        .scrollClipDisabled()
        .onScrollGeometryChange(for: CGFloat.self) { geometry in
            geometry.contentOffset.y + geometry.contentInsets.top
        } action: { _, newOffset in
            guard abs(newOffset - scrollOffset) > 0.5 else { return }
            var transaction = SwiftUI.Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                scrollOffset = newOffset
            }
        }
        .background { homeScrollBackground }
        .background {
            if #available(iOS 27.1, *) {
                ToolbarVerticalEdgeObserver { verticalBarEdge = $0 }
            }
        }
    }

    private func updateSideInsets(leading: CGFloat, trailing: CGFloat) {
        guard leading != sideLeadingInset || trailing != sideTrailingInset else { return }
        var transaction = SwiftUI.Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            sideLeadingInset = leading
            sideTrailingInset = trailing
        }
    }

    private var homeScrollBackground: some View {
        ZStack(alignment: .top) {
            AppTheme.background
                .ignoresSafeArea()
                // Flat page fill under Duo’s vertical tab bar.
                .appBackgroundExtension()
            heroHeaderWash
                .frame(maxWidth: .infinity)
                // Extra height so parallax offset never flashes the page canvas.
                .frame(height: 640)
                .offset(y: -parallaxOffset * Self.parallaxFactor)
                .ignoresSafeArea(edges: .top)
                .animation(.snappy(duration: 0.28), value: showingProHeader)
                .animation(.snappy(duration: 0.28), value: proStore.headerStyle)
        }
    }

    private var overviewHero: some View {
        VStack(alignment: .leading, spacing: AppLayout.stack) {
            VStack(alignment: .leading, spacing: Self.headerToBalanceSpacing) {
                headerBar
                monthBalanceBlock
            }
            // Monthly Recap entry point — temporarily disabled.
            if MonthlyRecapEngine.isEnabled, let monthlyRecap {
                MonthlyRecapEntryCard(
                    data: monthlyRecap,
                    style: .onHeader,
                    onOpen: { activeRecap = monthlyRecap },
                    onDismiss: {
                        withAnimation(.snappy(duration: 0.28)) {
                            recapDismissal.dismiss(monthlyRecap.monthStart, calendar: calendar)
                        }
                    }
                )
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, AppLayout.screen)
        .appReadableWidth()
        .padding(.bottom, Self.heroBottomPadding + Self.sheetRadius)
        .padding(.top, Self.heroTopPadding)
        .padding(.top, Self.heroBleed)
        .background {
            heroBackdrop
                // Match outer wash screen-space lag; fixed bleed avoids per-frame layout.
                .padding(.bottom, 96)
                .offset(y: parallaxOffset * Self.parallaxFactor)
                // Extend this hero-height wash under Duo’s status column.
                // Keep it rectangular — never extend the rounded content sheet.
                .appBackgroundExtension()
        }
        .padding(.top, -Self.heroBleed)
        .animation(.snappy(duration: 0.28), value: showingProHeader)
        .animation(.snappy(duration: 0.28), value: proStore.headerStyle)
        .animation(.snappy(duration: 0.28), value: monthlyRecap?.monthStart)
    }

    private var monthlyRecap: MonthlyRecapData? {
        guard MonthlyRecapEngine.isEnabled else { return nil }
        guard let recap = MonthlyRecapEngine.generate(month: selectedMonth, store: store) else {
            return nil
        }
        guard !recapDismissal.isDismissed(recap.monthStart, calendar: calendar) else {
            return nil
        }
        return recap
    }

    private var heroHeaderWash: some View {
        proStore.headerStyle.wash
    }

    private var heroBackdrop: some View {
        ZStack(alignment: .bottom) {
            heroHeaderWash
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            proStore.headerStyle.overlay
                .padding(.top, 112)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        // Unclipped so appBackgroundExtension can continue under Duo’s side column.
    }

    private var heroTopColor: Color {
        proStore.headerStyle.top
    }

    private var monthBalanceBlock: some View {
        let spendingOnly = store.showSpendingOnly
        let label = spendingOnly ? "Spent this month" : "Net this month"
        let amountText = spendingOnly
            ? store.display(heroAmount)
            : store.display(heroAmount, signed: true)
        let accessibilityAmount = spendingOnly
            ? store.format(heroAmount)
            : store.format(heroAmount, signed: true)

        return VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.app(size: AppType.headline, weight: .medium))
                .foregroundStyle(AppTheme.headerMuted)

            Group {
                if spendingOnly {
                    Button {
                        selectedBreakdown = .expense
                    } label: {
                        Text(amountText)
                            .font(.app(size: AppType.hero, weight: .bold, design: .rounded))
                            .foregroundStyle(AppTheme.headerPrimary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Shows spending by category")
                } else {
                    Text(amountText)
                        .font(.app(size: AppType.hero, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.headerPrimary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentTransition(.numericText())
            .animation(.snappy(duration: 0.22), value: heroAmount)
            .animation(.snappy(duration: 0.22), value: spendingOnly)
            .privacySensitive()
            .accessibilityLabel("\(label) \(accessibilityAmount)")

            if let comparison = monthComparison {
                Button {
                    showMonthComparison = true
                } label: {
                    HStack(spacing: 5) {
                        AppIcon(comparison.icon, size: 10)
                        Text(comparison.text)
                            .font(.app(size: AppType.footnote, weight: .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .contentTransition(.opacity)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(AppTheme.headerSecondary)
                    }
                    .foregroundStyle(comparison.tint)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
                .privacySensitive()
                .accessibilityLabel(comparison.accessibilityLabel)
                .accessibilityHint("Shows this month versus last month")
            }
        }
    }

    // The content below the header curves over the gradient, so the blue
    // stays visible in the two top corners.
    private static let sheetRadius: CGFloat = 28
    private static let heroBleed: CGFloat = 180
    private static let heroTopPadding: CGFloat = 12
    private static let heroBottomPadding: CGFloat = 16
    /// Gap between the home nav row and the net/spent amount block.
    private static let headerToBalanceSpacing: CGFloat = 10
    private static let parallaxFactor: CGFloat = 0.42


    private var contentSheet: some View {
        VStack(alignment: .leading, spacing: AppLayout.section) {
            if store.isPersistenceSuspended {
                StorageRecoveryBanner {
                    tabs.showStorageRecovery = true
                }
            }
            featuresSection
            budgetSection
            recentSection
            goalsAndRecurringSection
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .padding(.horizontal, AppLayout.screen)
        .appReadableWidth()
        .padding(.top, AppLayout.section)
        .background(alignment: .top) {
            // Tall fill so short pages never reveal the hero wash underneath.
            UnevenRoundedRectangle(
                topLeadingRadius: sheetCornerRadius(for: .leading),
                topTrailingRadius: sheetCornerRadius(for: .trailing),
                style: .continuous
            )
            .fill(AppTheme.background)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 900, alignment: .top)
        }
        .padding(.top, -Self.sheetRadius)
    }

    /// Square the corner that meets a vertical tab/status column so the sheet
    /// doesn’t carve a notch beside the rail.
    private func sheetCornerRadius(for edge: HorizontalEdge) -> CGFloat {
        if verticalBarEdge == edge { return 0 }
        let inset = edge == .leading ? sideLeadingInset : sideTrailingInset
        return inset > 24 ? 0 : Self.sheetRadius
    }

    private var monthExpense: Double {
        store.totalExpense(in: monthInterval)
    }

    private var headerBar: some View {
        HStack(alignment: .center) {
            HStack(alignment: .center, spacing: 1) {
                BrandLogo(style: .home)
                if proStore.isPro {
                    Button {
                        showUpgrade = true
                    } label: {
                        BrandPlusMark(color: .white, size: 13)
                            .offset(y: -3)
                            .frame(width: AppLayout.compactIcon, height: AppLayout.rowIcon, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Plus is active")
                    .accessibilityHint("Shows your Plus plan")
                }
            }
            Spacer()
            notificationsButton
        }
    }

    private var notificationsButton: some View {
        Button {
            showNotifications = true
        } label: {
            AppIcon(.bell)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(AppTheme.headerPrimary)
                .frame(width: AppLayout.rowIcon, height: AppLayout.rowIcon)
                .overlay(alignment: .topTrailing) {
                    if store.unreadNotificationCount > 0 {
                        Circle()
                            .fill(AppTheme.headerPrimary)
                            .frame(width: 8, height: 8)
                            .overlay {
                                Circle()
                                    .stroke(heroTopColor, lineWidth: 1.5)
                            }
                            .offset(x: -2, y: 2)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            store.unreadNotificationCount > 0
                ? "Notifications, \(store.unreadNotificationCount) unread"
                : "Notifications"
        )
    }

    private var featuresSection: some View {
        VStack(alignment: .leading, spacing: AppLayout.stack) {
            featureBanner(
                "Net worth",
                art: "shortcut-worth",
                detail: netWorthBannerDetail
            ) {
                NetWorthView()
            }

            if store.budgetLimits.isEmpty {
                featureBannerButton(
                    "Budget",
                    art: "shortcut-budget",
                    detail: "Set a monthly budget",
                    hint: "Set up your budget"
                ) {
                    showBudget = true
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Features")
    }

    private var netWorthBannerDetail: String {
        if store.accounts.isEmpty && store.assets.isEmpty {
            return "Accounts & assets"
        }
        return store.display(store.netWorth)
    }

    private func featureBanner<Destination: View>(
        _ title: LocalizedStringKey,
        art: String,
        detail: String,
        @ViewBuilder destination: () -> Destination
    ) -> some View {
        featureBanner(title, detail: detail, destination: destination) {
            Image(art)
                .renderingMode(.original)
                .resizable()
                .scaledToFit()
                .frame(width: AppLayout.rowIcon, height: AppLayout.rowIcon)
                .accessibilityHidden(true)
        }
    }

    private func featureBanner<Destination: View, Icon: View>(
        _ title: LocalizedStringKey,
        detail: String,
        @ViewBuilder destination: () -> Destination,
        @ViewBuilder icon: () -> Icon
    ) -> some View {
        NavigationLink(destination: destination) {
            featureBannerLabel(title, detail: detail, icon: icon)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(detail)
    }

    private func featureBannerButton(
        _ title: LocalizedStringKey,
        art: String,
        detail: String,
        label: LocalizedStringKey? = nil,
        hint: LocalizedStringKey,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            featureBannerLabel(title, detail: detail) {
                Image(art)
                    .renderingMode(.original)
                    .resizable()
                    .scaledToFit()
                    .frame(width: AppLayout.rowIcon, height: AppLayout.rowIcon)
                    .accessibilityHidden(true)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label ?? title)
        .accessibilityValue(detail)
        .accessibilityHint(hint)
    }

    private func featureBannerLabel<Icon: View>(
        _ title: LocalizedStringKey,
        detail: String,
        @ViewBuilder icon: () -> Icon
    ) -> some View {
        HStack(spacing: AppLayout.rowIconSpacing) {
            icon()

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.app(size: AppType.headline, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)

                Text(detail)
                    .font(.app(size: AppType.subhead, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .privacySensitive()
            }

            Spacer(minLength: 8)

            Image(systemName: "chevron.right")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(AppTheme.textSecondary.opacity(0.55))
        }
        .appRow()
        .appOutlined()
        .contentShape(RoundedRectangle(cornerRadius: AppLayout.radius, style: .continuous))
    }

    @ViewBuilder
    private var budgetSection: some View {
        if let budget = homeBudget {
            budgetCard(budget)
        }
    }

    private var homeBudget: HomeBudgetSnapshot? {
        guard !store.budgetLimits.isEmpty else { return nil }
        let period: BudgetPeriod = store.hasBudgets(for: .monthly) ? .monthly : .weekly
        let spent = store.totalBudgetSpent(for: period, around: .now)
        let limit = store.totalBudgetLimit(for: period)
        let remaining = limit - spent
        let pace = period.pace(around: .now, calendar: calendar)
        let progress = limit > 0 ? spent / limit : 0
        return HomeBudgetSnapshot(
            period: period,
            remaining: remaining,
            dailySafe: pace.dailySafe(remaining: remaining),
            progress: progress
        )
    }

    private func budgetCard(_ budget: HomeBudgetSnapshot) -> some View {
        let remaining = budget.remaining
        let over = remaining < 0
        let percentUsed = Int((budget.progress * 100).rounded())
        let percentLeft = max(100 - percentUsed, 0)
        let barColor = budgetBarColor(progress: budget.progress, remaining: remaining)
        let title = over ? L10n.string("Over budget") : budget.period.remainingTitle
        let supportingLine: String? = {
            if over { return budgetStatusLine }
            return "\(L10n.string("Safe today")) · \(store.display(budget.dailySafe))"
        }()
        let supportingColor: Color = over ? AppTheme.expense : AppTheme.textSecondary
        let accessibilityLabel = over
            ? "Budget, over by \(store.format(abs(remaining))), \(percentUsed) percent spent"
            : "\(title) \(store.format(remaining)), \(L10n.string("Safe today")) \(store.format(budget.dailySafe)), \(percentLeft) percent left"

        return Button {
            showBudget = true
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Text(title)
                        .font(.app(size: AppType.title, weight: .bold))
                        .foregroundStyle(AppTheme.textPrimary)

                    Spacer(minLength: 4)

                    Text(over ? "\(percentUsed)% spent" : "\(percentLeft)% left")
                        .font(.app(size: AppType.footnote, weight: .semibold))
                        .foregroundStyle(barColor)

                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(AppTheme.textSecondary)
                }

                AppMoneyText(
                    text: store.display(abs(remaining)),
                    style: .card,
                    color: over ? AppTheme.expense : AppTheme.textPrimary,
                    minimumScaleFactor: 0.6
                )
                .frame(maxWidth: .infinity, alignment: .leading)

                if let supportingLine {
                    Text(supportingLine)
                        .font(.app(size: AppType.footnote, weight: .medium))
                        .foregroundStyle(supportingColor)
                        .privacySensitive()
                }

                ProgressTrack(
                    progress: budget.progress,
                    color: over ? AppTheme.expense : barColor
                )
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .appOutlined()
            .contentShape(RoundedRectangle(cornerRadius: AppLayout.radius, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityHint("View budget details")
    }

    private var budgetStatusLine: String? {
        let envelopes = store.budgetEnvelopes(around: .now, calendar: calendar)
        let over = envelopes.filter(\.isOver)
        if over.count == 1 {
            return L10n.string("\(over[0].category.title) is over budget")
        }
        if over.count > 1 {
            return L10n.string("\(over.count) categories over budget")
        }
        let near = envelopes.filter(\.isNearLimit)
        if near.count == 1 {
            return L10n.string("\(near[0].category.title) is near the limit")
        }
        if near.count > 1 {
            return L10n.string("\(near.count) categories near the limit")
        }
        return nil
    }

    private func budgetBarColor(progress: Double, remaining: Double) -> Color {
        if remaining < 0 { return AppTheme.expense }
        if progress >= 0.8 { return AppTheme.caution }
        return AppTheme.accent
    }

    private var recentTransactions: [Transaction] {
        return Array(
            store.transactions(in: monthInterval)
                .sorted { $0.date > $1.date }
                .prefix(3)
        )
    }

    private var goalsAndRecurringSection: some View {
        VStack(alignment: .leading, spacing: AppLayout.stack) {
            featureBanner(
                "Goals",
                art: "shortcut-goals",
                detail: goalsBannerDetail
            ) {
                GoalsView()
            }

            featureBanner(
                "Recurring",
                art: "shortcut-recurring",
                detail: recurringBannerDetail
            ) {
                RecurringTransactionsView()
            }
        }
    }

    private var goalsBannerDetail: String {
        let active = store.activeGoals.count
        if active == 0 {
            return store.goals.isEmpty ? "Save for something" : "All goals reached"
        }
        return active == 1 ? "1 active goal" : "\(active) active goals"
    }

    private var recurringBannerDetail: String {
        let upcoming = store.upcomingRecurrings.count
        if upcoming == 0 {
            return store.recurrings.isEmpty ? "Bills & subscriptions" : "All caught up"
        }
        return upcoming == 1 ? "1 upcoming" : "\(upcoming) upcoming"
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            AppSectionHeader("Recent") {
                if !recentTransactions.isEmpty {
                    Button {
                        tabs.selectedTab = .history
                    } label: {
                        AppSeeAllLabel()
                    }
                    .buttonStyle(.plain)
                }
            }

            if recentTransactions.isEmpty {
                emptyState
            } else {
                VStack(spacing: 0) {
                    ForEach(recentTransactions) { transaction in
                        SwipeToDelete {
                            requestDelete(transaction)
                        } content: {
                            Button {
                                selectedTransaction = transaction
                            } label: {
                                TransactionRow(
                                    transaction: transaction,
                                    formattedAmount: signedText(for: transaction)
                                )
                            }
                            .buttonStyle(.plain)
                            .appRowSeparator(
                                visible: !recentTransactions.isLast(transaction),
                                inset: AppLayout.listSeparatorInset
                            )
                        }
                        .contextMenu {
                            Button {
                                editingTransaction = transaction
                            } label: {
                                Label { Text("Edit") } icon: { AppIcon(.pencil) }
                            }
                            Button(role: .destructive) {
                                requestDelete(transaction)
                            } label: {
                                Label { Text("Delete") } icon: { AppIcon(.trash) }
                            }
                        }
                        .accessibilityAction(named: "Edit") {
                            editingTransaction = transaction
                        }
                        .accessibilityAction(named: "Delete") {
                            requestDelete(transaction)
                        }
                        .transition(.asymmetric(
                            insertion: .opacity,
                            removal: .opacity.combined(with: .move(edge: .trailing))
                        ))
                    }
                }
                .appOutlined()
                .animation(.snappy(duration: 0.28), value: recentTransactions.map(\.id))
            }
        }
    }

    private var emptyTitle: String {
        store.transactions.isEmpty ? "No transactions yet" : "No transactions this month"
    }

    private var emptyState: some View {
        FullPageEmptyState(
            icon: .listDetails,
            title: emptyTitle,
            actionTitle: "Add a transaction",
            action: { showAddTransaction = true },
            fillsBackground: false,
            placement: .section
        )
    }

    private func consumeRoute() {
        guard let route = tabs.pendingRoute else { return }
        switch route {
        case .add:
            break
        case .notifications:
            showNotifications = true
            tabs.pendingRoute = nil
        case .goal(let id):
            openGoalID = id
            tabs.pendingRoute = nil
        case .recurring(let id):
            openRecurringID = id
            tabs.pendingRoute = nil
        case .trip, .trips:
            tabs.pendingRoute = nil
        case .budget:
            showBudget = true
            tabs.pendingRoute = nil
        }
    }

    private func signedText(for transaction: Transaction) -> String {
        transaction.signedAmountText(store.display(transaction.amount))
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

private struct HomeBudgetSnapshot {
    let period: BudgetPeriod
    let remaining: Double
    let dailySafe: Double
    let progress: Double
}

private struct MonthComparisonInfo {
    let text: String
    let tint: Color
    let icon: AppIconName
    let accessibilityLabel: String
}

private struct HomeNavigationDestinations: ViewModifier {
    let selectedMonth: Date
    @Binding var selectedBreakdown: TransactionType?
    @Binding var showMonthComparison: Bool
    @Binding var showNotifications: Bool
    @Binding var openGoalID: UUID?
    @Binding var openRecurringID: UUID?
    @Binding var showBudget: Bool

    func body(content: Content) -> some View {
        content
            .navigationDestination(item: $selectedBreakdown) { type in
                breakdownDestination(type)
            }
            .navigationDestination(isPresented: $showMonthComparison) {
                PeriodComparisonView(date: selectedMonth, period: .month)
            }
            .navigationDestination(isPresented: $showNotifications) {
                NotificationCenterView()
            }
            .navigationDestination(item: $openGoalID) { id in
                GoalDetailView(goalID: id)
            }
            .navigationDestination(item: $openRecurringID) { id in
                RecurringDetailView(recurringID: id)
            }
            .navigationDestination(isPresented: $showBudget) {
                BudgetView()
            }
    }

    @ViewBuilder
    private func breakdownDestination(_ type: TransactionType) -> some View {
        TypeBreakdownView(type: type, month: selectedMonth)
    }
}

private struct HomeSheets: ViewModifier {
    @Environment(TransactionStore.self) private var store
    @Binding var showAddTransaction: Bool
    @Binding var editingTransaction: Transaction?
    @Binding var selectedTransaction: Transaction?
    @Binding var showScan: Bool
    @Binding var showUpgrade: Bool

    func body(content: Content) -> some View {
        content
            .fullScreenCover(isPresented: $showAddTransaction) {
                AddTransactionView()
            }
            .fullScreenCover(item: $editingTransaction) { transaction in
                AddTransactionView(existing: transaction)
            }
            .sheet(item: $selectedTransaction) { transaction in
                TransactionDetailView(transactionID: transaction.id)
            }
            .sheet(isPresented: $showScan) {
                ScanTransactionsView()
            }
            .sheet(isPresented: $showUpgrade) {
                UpgradeProView()
                    .sheetPresentation()
                    .followsAppAppearance(store.appearance)
            }
    }
}

/// Configures the hosting UIScrollView: smoother deceleration, bottom bounce,
/// and a hard stop above the home hero (no pull-down at top).
/// Also reports the window safe-area insets so Home can square the sheet
/// corner against iPhone Duo’s vertical status / tab column.
private struct HomeScrollViewConfigurator: UIViewRepresentable {
    var onWindowSafeAreaChange: (UIEdgeInsets) -> Void

    func makeUIView(context: Context) -> Detector {
        let view = Detector()
        view.onWindowSafeAreaChange = onWindowSafeAreaChange
        return view
    }

    func updateUIView(_ uiView: Detector, context: Context) {
        uiView.onWindowSafeAreaChange = onWindowSafeAreaChange
        uiView.configure()
    }

    final class Detector: UIView {
        var onWindowSafeAreaChange: ((UIEdgeInsets) -> Void)?
        private var offsetObservation: NSKeyValueObservation?
        private weak var observedScrollView: UIScrollView?
        private var isClamping = false
        private var didApplyScrollFeel = false
        private var lastReportedInsets: UIEdgeInsets = .zero

        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
            backgroundColor = .clear
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        deinit {
            offsetObservation?.invalidate()
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            configure()
            DispatchQueue.main.async { [weak self] in
                self?.configure()
            }
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            configure()
        }

        func configure() {
            reportWindowSafeArea()
            guard let scrollView = resolveScrollView() else { return }
            observe(scrollView)
        }

        private func reportWindowSafeArea() {
            guard let window else { return }
            let insets = window.safeAreaInsets
            guard insets != lastReportedInsets else { return }
            lastReportedInsets = insets
            DispatchQueue.main.async { [onWindowSafeAreaChange] in
                onWindowSafeAreaChange?(insets)
            }
        }

        private func resolveScrollView() -> UIScrollView? {
            if let found = enclosingScrollView() {
                return found
            }
            // Fallback: largest vertical scroll view in the hosting VC / window.
            let root = hostingView() ?? window
            guard let root else { return nil }
            return Self.allScrollViews(in: root)
                .filter { $0.bounds.height > 100 }
                .max { lhs, rhs in
                    lhs.bounds.height * lhs.bounds.width < rhs.bounds.height * rhs.bounds.width
                }
        }

        private func hostingView() -> UIView? {
            var responder: UIResponder? = self
            while let current = responder {
                if let viewController = current as? UIViewController {
                    return viewController.view
                }
                responder = current.next
            }
            return nil
        }

        private func enclosingScrollView() -> UIScrollView? {
            var node: UIView? = self
            while let current = node {
                if let scrollView = current as? UIScrollView {
                    return scrollView
                }
                if let parent = current.superview {
                    for sibling in parent.subviews where sibling !== current {
                        if let scrollView = sibling as? UIScrollView {
                            return scrollView
                        }
                    }
                }
                node = current.superview
            }
            return nil
        }

        private static func allScrollViews(in root: UIView) -> [UIScrollView] {
            var result: [UIScrollView] = []
            if let scrollView = root as? UIScrollView {
                result.append(scrollView)
            }
            for child in root.subviews {
                result.append(contentsOf: allScrollViews(in: child))
            }
            return result
        }

        private func observe(_ scrollView: UIScrollView) {
            if observedScrollView !== scrollView {
                offsetObservation?.invalidate()
                observedScrollView = scrollView
                didApplyScrollFeel = false
                offsetObservation = scrollView.observe(\.contentOffset, options: [.new]) { [weak self] scrollView, _ in
                    self?.lockTopPull(scrollView)
                }
            }
            applyScrollFeelIfNeeded(scrollView)
            lockTopPull(scrollView)
        }

        /// Longer coast + bottom rubber-band; top stay locked separately.
        private func applyScrollFeelIfNeeded(_ scrollView: UIScrollView) {
            // Re-assert bounce each configure — SwiftUI can flip these back.
            scrollView.bounces = true
            scrollView.bouncesVertically = true
            scrollView.alwaysBounceVertical = true
            guard !didApplyScrollFeel else { return }
            didApplyScrollFeel = true
            scrollView.decelerationRate = .normal
            scrollView.isDirectionalLockEnabled = true
        }

        /// Keep the hero from being pulled down while allowing bottom bounce.
        private func lockTopPull(_ scrollView: UIScrollView) {
            let minY = -scrollView.adjustedContentInset.top
            guard !isClamping, scrollView.contentOffset.y < minY - 0.5 else { return }
            isClamping = true
            scrollView.setContentOffset(
                CGPoint(x: scrollView.contentOffset.x, y: minY),
                animated: false
            )
            isClamping = false
        }
    }
}

@available(iOS 27.1, *)
private struct ToolbarVerticalEdgeObserver: View {
    @Environment(\.toolbarVerticalEdge) private var toolbarVerticalEdge
    var onChange: (HorizontalEdge?) -> Void

    var body: some View {
        Color.clear
            .accessibilityHidden(true)
            .onAppear { onChange(toolbarVerticalEdge) }
            .onChange(of: toolbarVerticalEdge) { _, newValue in
                onChange(newValue)
            }
    }
}
