//
//  TransactionStore.swift
//  Pock
//

import Foundation
import SwiftUI

@Observable
final class TransactionStore {
    static let shared = TransactionStore()

    private(set) var transactions: [Transaction] = [] {
        didSet { invalidateTransactionCaches() }
    }
    private(set) var recurrings: [RecurringTransaction] = []
    private(set) var goals: [FinancialGoal] = []
    private(set) var trips: [Trip] = []
    private(set) var tripModeEnabled = false
    private(set) var currentTripID: UUID?
    private(set) var assets: [NetWorthAsset] = [] {
        didSet { netWorthHistoryCache = nil }
    }
    private(set) var accounts: [Account] = [] {
        didSet { netWorthHistoryCache = nil }
    }
    private(set) var accountTransfers: [AccountTransfer] = []
    private(set) var netWorthSnapshots: [NetWorthSnapshot] = [] {
        didSet { netWorthHistoryCache = nil }
    }
    private(set) var budgetLimits: [SpendCategory: CategoryBudget] = [:]
    var currencyCode: String = "IDR"
    private(set) var appearance: AppAppearance = .system
    private(set) var appFont: AppFontChoice = .system
    private(set) var language: AppLanguage = .system
    private(set) var hiddenExpenseCategories: Set<SpendCategory> = []
    private(set) var hiddenIncomeCategories: Set<SpendCategory> = []
    private(set) var notificationSettings: NotificationSettings = .default
    private(set) var notifications: [AppNotification] = []
    private(set) var userName = ""
    private(set) var userAge: Int?
    private(set) var hasCompletedOnboarding = false
    /// First cold-launch iCloud restore finished (or skipped for returning users).
    private(set) var isLaunchCloudResolved = false
    private(set) var isDemoMode = false
    private(set) var hasUsedDemo = false
    private(set) var demoStartedAt: Date?
    private(set) var demoDidExpire = false
#if DEBUG
    private(set) var debugDemoUnlimited = false
#endif
    private(set) var lockEnabled = false
    /// When true, Home and summaries emphasize spending and hide income / net.
    private(set) var showSpendingOnly = false
    private(set) var iCloudBackupEnabled = true
    private(set) var dataUpdatedAt = Date.distantPast

    /// Non-nil when a persisted collection existed but could not be decoded.
    /// Every write is suspended while it is set — see `StorageFailure`.
    private(set) var storageFailure: StorageFailure?

    /// A recoverable copy of the local state that a newer iCloud snapshot
    /// replaced, surfaced so the user can undo an unwanted cross-device merge.
    private(set) var replacedByCloudRestore: PockCloudSnapshot?

    /// `true` while a failed read has suspended persistence. Nothing may write
    /// local data, refresh the widget, or push to iCloud in this state.
    var isPersistenceSuspended: Bool { storageFailure != nil }

    private let transactionsKey = "pock.transactions.idr"
    private let currencyKey = "pock.currency"
    private let appearanceKey = "pock.appearance"
    private let appFontKey = "pock.appFont"
    private let hiddenExpenseCategoriesKey = "pock.hiddenCategories.expense"
    private let hiddenIncomeCategoriesKey = "pock.hiddenCategories.income"
    private let lastExpenseCategoryKey = "pock.lastCategory.expense"
    private let lastIncomeCategoryKey = "pock.lastCategory.income"
    private let recurringsKey = "pock.recurrings"
    private let goalsKey = "pock.goals"
    private let tripsKey = "pock.trips"
    private let tripModeEnabledKey = "pock.tripModeEnabled"
    private let currentTripIDKey = "pock.currentTripID"
    private let assetsKey = "pock.assets"
    private let accountsKey = "pock.accounts"
    private let accountTransfersKey = "pock.accountTransfers"
    private let netWorthSnapshotsKey = "pock.netWorthSnapshots"
    private let budgetLimitsKey = "pock.budgetLimits"
    private let demoModeKey = "pock.demoMode"
    private let demoUsedKey = "pock.demoUsed"
    private let demoStartedAtKey = "pock.demoStartedAt"
    private let demoDataGeneratedAtKey = "pock.demoDataGeneratedAt"
#if DEBUG
    private let debugDemoUnlimitedKey = "pock.debugDemoUnlimited"
#endif
    private let didRetireAutoSeedKey = "pock.didRetireAutoSeed"
    static let demoDuration: TimeInterval = 24 * 60 * 60
    private let notificationSettingsKey = "pock.notifications.settings"
    private let notificationsKey = "pock.notifications.inbox"
    private let userNameKey = "pock.profile.name"
    private let userAgeKey = "pock.profile.age"
    private let didOnboardKey = "pock.onboarding.completed"
    private let lockEnabledKey = "pock.lockEnabled"
    private let showSpendingOnlyKey = "pock.showSpendingOnly"
    private let iCloudBackupKey = "pock.iCloudBackup"
    private let dataUpdatedAtKey = "pock.dataUpdatedAt"
    @ObservationIgnored
    private var notificationSyncGeneration = 0
    @ObservationIgnored
    private var notificationSyncTask: Task<Void, Never>?
    @ObservationIgnored
    private var pendingImmediateNotifications: [String: PlannedLocalNotification] = [:]
    @ObservationIgnored
    private var cloudBackupGeneration = 0
    @ObservationIgnored
    private var applyingCloudSnapshot = false
    @ObservationIgnored
    private var loadFailures: [StorageFailure.Item] = []
    /// Observable generation for memoized transaction reads. Lists that only
    /// call `transactions(in:)` / totals must keep an Observation dependency
    /// across cache hits, or Home / History stay stale after add / delete / reset.
    private(set) var transactionsRevision: UInt64 = 0
    @ObservationIgnored
    private var transactionSummaryCache: [TransactionSummaryKey: TransactionSummary] = [:]
    @ObservationIgnored
    private var newestTransactionsCache: [Transaction]?
    @ObservationIgnored
    private var largestTransactionsCache: [Transaction]?
    @ObservationIgnored
    private var netWorthHistoryCache: (key: NetWorthHistoryCacheKey, points: [NetWorthChartPoint])?

    private struct NetWorthHistoryCacheKey: Equatable {
        var start: Date
        var end: Date
        var snapshotCount: Int
        var lastSnapshotValue: Double
        var lastSnapshotDate: TimeInterval
        var netWorth: Double
    }

    private struct TransactionSummaryKey: Hashable {
        var revision: UInt64
        var start: Date?
        var end: Date?
        var tripID: UUID?
    }

    private struct TransactionSummary {
        var items: [Transaction] = []
        var balance = 0.0
        var income = 0.0
        var expense = 0.0
        var categoryTotals: [TransactionType: [SpendCategory: Double]] = [:]
    }

    private func invalidateTransactionCaches() {
        transactionsRevision &+= 1
        transactionSummaryCache.removeAll(keepingCapacity: true)
        newestTransactionsCache = nil
        largestTransactionsCache = nil
    }

    /// Single-pass aggregate over `transactions`, memoized by interval + trip.
    private func transactionSummary(
        in interval: DateInterval? = nil,
        tripID: UUID? = nil
    ) -> TransactionSummary {
        // Touch revision + source before any cache return so Swift Observation
        // keeps list views subscribed after add / delete / reset.
        let revision = transactionsRevision
        let source = transactions
        let key = TransactionSummaryKey(
            revision: revision,
            start: interval?.start,
            end: interval?.end,
            tripID: tripID
        )
        if let cached = transactionSummaryCache[key] {
            return cached
        }

        var summary = TransactionSummary()
        summary.items.reserveCapacity(source.count)

        for transaction in source {
            if let interval, !isInPeriod(transaction.date, interval) { continue }
            guard matchesTrip(transaction, tripID) else { continue }

            summary.items.append(transaction)
            summary.balance += transaction.signedAmount

            switch transaction.type {
            case .income:
                summary.income += transaction.amount
                summary.categoryTotals[.income, default: [:]][transaction.category, default: 0] += transaction.amount
            case .expense:
                summary.expense += transaction.amount
                summary.categoryTotals[.expense, default: [:]][transaction.category, default: 0] += transaction.amount
            }
        }

        transactionSummaryCache[key] = summary
        return summary
    }

    init() {
        load()
        // Returning users skip the “looking for data” gate; first-time / reinstall
        // waits until the initial iCloud restore settles so onboarding doesn’t flash.
        isLaunchCloudResolved = hasCompletedOnboarding
        syncWidget()
        Task { @MainActor in
            await resolveLaunchCloud()
        }
    }

    /// Resolve iCloud before housekeeping writes so materializing recurrings
    /// cannot restamp `dataUpdatedAt` and make a newer cloud snapshot look stale.
    private func resolveLaunchCloud() async {
        let started = Date()
        let checkingCloud = iCloudBackupEnabled && CloudBackup.shared.isAvailable
        _ = await CloudBackup.shared.restoreIfNeeded(into: self)
        runLaunchHousekeeping()

        if !isLaunchCloudResolved {
            let elapsed = Date().timeIntervalSince(started)
            // Keep a short beat only when we actually queried iCloud; otherwise
            // dismiss quickly so first launch doesn’t feel artificially slow.
            let minimum: TimeInterval = checkingCloud ? 0.75 : 0.2
            if elapsed < minimum {
                try? await Task.sleep(for: .seconds(minimum - elapsed))
            }
            isLaunchCloudResolved = true
        }
    }

    /// Foreground refresh. Resolves iCloud before any write for the same reason
    /// `init` does: housekeeping writes would otherwise restamp `dataUpdatedAt`
    /// and make a newer cloud snapshot look stale.
    func refreshOnForeground() async {
        _ = await CloudBackup.shared.restoreIfNeeded(into: self)
        guard storageFailure == nil else { return }
        enforceDemoLimit()
        refreshDemoDataIfNeeded()
        materializeDueRecurringTransactions()
        captureNetWorthSnapshot()
        syncWidget()
        syncNotifications()
    }

    /// Deferred launch work that mutates stored data. Skipped entirely while a
    /// read has failed, because it would otherwise persist and sync the empty
    /// collections left behind by the failure.
    private func runLaunchHousekeeping() {
        guard storageFailure == nil else { return }
        migrateToIDRIfNeeded()
        retireLegacyAutoSeedIfNeeded()
        enforceDemoLimit()
        refreshDemoDataIfNeeded()
        materializeDueRecurringTransactions()
        ensureNetWorthHistory()
        syncWidget()
    }

    var hasFinancialData: Bool {
        !(transactions.isEmpty
            && recurrings.isEmpty
            && goals.isEmpty
            && trips.isEmpty
            && assets.isEmpty
            && accounts.isEmpty
            && budgetLimits.isEmpty)
    }

    var balance: Double {
        transactionSummary().balance
    }

    var totalIncome: Double {
        transactionSummary().income
    }

    var totalExpense: Double {
        transactionSummary().expense
    }

    var recentTransactions: [Transaction] {
        _ = transactionsRevision
        let source = transactions
        if let newestTransactionsCache { return newestTransactionsCache }
        let sorted = source.sorted { $0.date > $1.date }
        newestTransactionsCache = sorted
        return sorted
    }

    var bigTransactions: [Transaction] {
        _ = transactionsRevision
        let source = transactions
        if let largestTransactionsCache { return largestTransactionsCache }
        let sorted = source.sorted {
            if $0.amount == $1.amount { return $0.date > $1.date }
            return $0.amount > $1.amount
        }
        largestTransactionsCache = sorted
        return sorted
    }

    var activeGoals: [FinancialGoal] {
        goals.filter { !$0.isCompleted }.sorted(by: Self.compareGoals)
    }

    var completedGoals: [FinancialGoal] {
        goals.filter(\.isCompleted).sorted { $0.savedAmount > $1.savedAmount }
    }

    var totalGoalTarget: Double {
        goals.reduce(0) { $0 + $1.targetAmount }
    }

    var totalGoalSaved: Double {
        goals.reduce(0) { $0 + $1.savedAmount }
    }

    var availableAfterGoals: Double {
        balance - totalGoalSaved
    }

    var totalAssetValue: Double {
        let fromAssets = assets.reduce(0) { $0 + ($1.kind.isLiability ? 0 : $1.currentValue) }
        return fromAssets + accountsAssetValue
    }

    var totalDebtValue: Double {
        let fromAssets = assets.reduce(0) { $0 + ($1.kind.isLiability ? $1.currentValue : 0) }
        return fromAssets + accountsLiabilityValue
    }

    var netWorth: Double {
        assets.reduce(0) { $0 + $1.signedValue } + accountsNetWorthContribution
    }

    /// Account balances included in Net Worth (matching app currency).
    var accountsNetWorthContribution: Double {
        netWorthAccounts.reduce(0) { $0 + $1.signedNetWorthValue }
    }

    var accountsAssetValue: Double {
        netWorthAccounts.reduce(0) { $0 + ($1.isLiability ? 0 : $1.balance) }
    }

    var accountsLiabilityValue: Double {
        netWorthAccounts.reduce(0) { $0 + ($1.isLiability ? abs($1.balance) : 0) }
    }

    var netWorthAccounts: [Account] {
        accounts.filter { $0.includeInNetWorth && $0.currencyCode == currencyCode }
    }

    var totalAccountsBalance: Double {
        accounts
            .filter { !$0.isLiability && $0.currencyCode == currencyCode }
            .reduce(0) { $0 + $1.balance }
    }

    var totalAccountsIncludedInNetWorth: Double {
        accountsAssetValue
    }

    var mainAccount: Account? {
        accounts.first(where: \.isMain)
    }

    var sortedAccounts: [Account] {
        accounts.sorted { lhs, rhs in
            if lhs.isMain != rhs.isMain { return lhs.isMain }
            if lhs.balance != rhs.balance { return abs(lhs.balance) > abs(rhs.balance) }
            return lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName) == .orderedAscending
        }
    }

    var holdings: [NetWorthAsset] {
        assets.filter { !$0.kind.isLiability }.sorted { $0.currentValue > $1.currentValue }
    }

    var debts: [NetWorthAsset] {
        assets.filter(\.kind.isLiability).sorted { $0.currentValue > $1.currentValue }
    }

    var netWorthHistoryStart: Date? {
        netWorthSnapshots.first.map { Calendar.current.startOfDay(for: $0.date) }
            ?? assets.map(\.createdAt).min().map { Calendar.current.startOfDay(for: $0) }
    }

    func assets(of kind: AssetKind) -> [NetWorthAsset] {
        assets.filter { $0.kind == kind }.sorted { $0.currentValue > $1.currentValue }
    }

    var budgetedCategories: [SpendCategory] {
        SpendCategory.defaults(for: .expense).filter { budgetLimits[$0] != nil }
    }

    var unbudgetedExpenseCategories: [SpendCategory] {
        visibleCategories(for: .expense).filter { budgetLimits[$0] == nil }
    }

    func hiddenCategories(for type: TransactionType) -> Set<SpendCategory> {
        switch type {
        case .expense: hiddenExpenseCategories
        case .income: hiddenIncomeCategories
        }
    }

    func visibleCategories(for type: TransactionType) -> [SpendCategory] {
        let hidden = hiddenCategories(for: type)
        return SpendCategory.defaults(for: type).filter { !hidden.contains($0) }
    }

    func pickerCategories(for type: TransactionType, including current: SpendCategory? = nil) -> [SpendCategory] {
        var items = visibleCategories(for: type)
        if let current, SpendCategory.defaults(for: type).contains(current), !items.contains(current) {
            let order = SpendCategory.defaults(for: type)
            items.append(current)
            items.sort { (order.firstIndex(of: $0) ?? .max) < (order.firstIndex(of: $1) ?? .max) }
        }
        return items
    }

    func recentMerchants(
        type: TransactionType,
        category: SpendCategory,
        limit: Int = 4
    ) -> [RecentMerchant] {
        var seen = Set<String>()
        var result: [RecentMerchant] = []

        for item in recentTransactions {
            guard item.type == type, item.category == category, item.recurringID == nil else { continue }
            let title = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty, item.amount > 0 else { continue }
            if title.caseInsensitiveCompare(category.title) == .orderedSame { continue }
            let key = title.lowercased()
            guard !seen.contains(key) else { continue }
            seen.insert(key)
            result.append(RecentMerchant(title: title, amount: item.amount))
            if result.count == limit { break }
        }

        return result
    }

    func isCategoryVisible(_ category: SpendCategory, for type: TransactionType) -> Bool {
        !hiddenCategories(for: type).contains(category)
    }

    func setCategoryVisible(_ category: SpendCategory, _ visible: Bool, for type: TransactionType) {
        guard SpendCategory.defaults(for: type).contains(category) else { return }
        var hidden = hiddenCategories(for: type)
        if visible {
            hidden.remove(category)
        } else {
            let remaining = SpendCategory.defaults(for: type).filter { $0 != category && !hidden.contains($0) }
            guard !remaining.isEmpty else { return }
            hidden.insert(category)
        }
        switch type {
        case .expense: hiddenExpenseCategories = hidden
        case .income: hiddenIncomeCategories = hidden
        }
        saveHiddenCategories()
    }

    /// Last category used in Catat for this type. Local-only (not iCloud).
    /// Falls back to Food (expense) / Salary (income) so Catat is ready without picking.
    func lastCategory(for type: TransactionType) -> SpendCategory {
        let visible = visibleCategories(for: type)
        let key = lastCategoryKey(for: type)
        if let raw = UserDefaults.standard.string(forKey: key),
           let category = SpendCategory(rawValue: raw),
           visible.contains(category) {
            return category
        }
        let preferred: SpendCategory = type == .expense ? .food : .salary
        if visible.contains(preferred) { return preferred }
        return visible.first ?? preferred
    }

    func rememberLastCategory(_ category: SpendCategory, for type: TransactionType) {
        guard SpendCategory.defaults(for: type).contains(category) else { return }
        UserDefaults.standard.set(category.rawValue, forKey: lastCategoryKey(for: type))
    }

    private func lastCategoryKey(for type: TransactionType) -> String {
        switch type {
        case .expense: lastExpenseCategoryKey
        case .income: lastIncomeCategoryKey
        }
    }

    private func clearLastCategories() {
        UserDefaults.standard.removeObject(forKey: lastExpenseCategoryKey)
        UserDefaults.standard.removeObject(forKey: lastIncomeCategoryKey)
    }

    var totalBudgetLimit: Double {
        totalBudgetLimit(for: .monthly)
    }

    func totalBudgetLimit(for period: BudgetPeriod) -> Double {
        budgetLimits.values
            .filter { $0.period == period }
            .reduce(0) { $0 + $1.amount }
    }

    func hasBudgets(for period: BudgetPeriod) -> Bool {
        budgetLimits.values.contains { $0.period == period }
    }

    func assetsByKind(liabilities: Bool = false) -> [(AssetKind, Double)] {
        var totals: [AssetKind: Double] = [:]
        for asset in assets where asset.kind.isLiability == liabilities {
            totals[asset.kind, default: 0] += asset.currentValue
        }
        return totals
            .map { ($0.key, $0.value) }
            .sorted { $0.1 > $1.1 }
    }

    func add(_ transaction: Transaction) {
        add([transaction])
    }

    func add(_ items: [Transaction]) {
        guard !items.isEmpty else { return }
        var didTouchAccounts = false
        for item in items.reversed() {
            applyAccountEffect(for: item, sign: 1)
            if item.accountID != nil { didTouchAccounts = true }
            transactions.insert(item, at: 0)
        }
        save()
        if didTouchAccounts {
            saveAccounts()
            captureNetWorthSnapshot()
        }
    }

    func update(_ transaction: Transaction) {
        guard let index = transactions.firstIndex(where: { $0.id == transaction.id }) else { return }
        let previous = transactions[index]
        applyAccountEffect(for: previous, sign: -1)
        applyAccountEffect(for: transaction, sign: 1)
        transactions[index] = transaction
        save()
        if previous.accountID != nil || transaction.accountID != nil {
            saveAccounts()
            captureNetWorthSnapshot()
        }
    }

    func transaction(id: UUID) -> Transaction? {
        transactions.first { $0.id == id }
    }

    func transactions(matching query: String) -> [Transaction] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        let needle = Self.searchNormalized(trimmed)
        let queryDigits = Self.searchDigits(trimmed)

        return transactions
            .filter { self.matches($0, needle: needle, queryDigits: queryDigits) }
            .sorted { $0.date > $1.date }
    }

    func delete(_ transaction: Transaction) {
        applyAccountEffect(for: transaction, sign: -1)
        let touched = transaction.accountID != nil
        transactions.removeAll { $0.id == transaction.id }
        save()
        if touched {
            saveAccounts()
            captureNetWorthSnapshot()
        }
    }

    func delete(at offsets: IndexSet, in list: [Transaction]) {
        let ids = offsets.map { list[$0].id }
        let removed = transactions.filter { ids.contains($0.id) }
        for item in removed {
            applyAccountEffect(for: item, sign: -1)
        }
        transactions.removeAll { ids.contains($0.id) }
        save()
        if removed.contains(where: { $0.accountID != nil }) {
            saveAccounts()
            captureNetWorthSnapshot()
        }
    }

    func updateCurrency(_ code: String) {
        // Currency is chosen during onboarding and locked afterward.
        guard !hasCompletedOnboarding else { return }
        guard code != currencyCode else { return }
        if code != "IDR", isDemoMode {
            disableDemoMode()
        }
        currencyCode = code
        UserDefaults.standard.set(code, forKey: currencyKey)
        syncWidget()
        scheduleCloudBackup()
    }

    func updateLockEnabled(_ enabled: Bool) {
        lockEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: lockEnabledKey)
    }

    func updateShowSpendingOnly(_ enabled: Bool) {
        guard showSpendingOnly != enabled else { return }
        showSpendingOnly = enabled
        UserDefaults.standard.set(enabled, forKey: showSpendingOnlyKey)
    }

    func updateiCloudBackupEnabled(_ enabled: Bool) {
        iCloudBackupEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: iCloudBackupKey)
        if enabled {
            Task { @MainActor in
                let restored = await CloudBackup.shared.restoreIfNeeded(into: self)
                if !restored {
                    scheduleCloudBackup(immediate: true)
                }
            }
        }
    }

    func updateAppearance(_ appearance: AppAppearance) {
        self.appearance = appearance
        UserDefaults.standard.set(appearance.rawValue, forKey: appearanceKey)
        scheduleCloudBackup()
    }

    func updateAppFont(_ appFont: AppFontChoice) {
        self.appFont = appFont
        AppTypography.shared.apply(appFont)
        UserDefaults.standard.set(appFont.rawValue, forKey: appFontKey)
        AppTabBarFont.apply(appFont)
        scheduleCloudBackup()
    }

    func updateLanguage(_ language: AppLanguage) {
        self.language = language
        language.persist()
        syncWidget()
        syncNotifications()
    }

    func completeOnboarding(name: String, age: Int?) {
        userName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        userAge = age
        UserDefaults.standard.set(userName, forKey: userNameKey)
        if let age {
            UserDefaults.standard.set(age, forKey: userAgeKey)
        } else {
            UserDefaults.standard.removeObject(forKey: userAgeKey)
        }
        scheduleCloudBackup()
        hasCompletedOnboarding = true
        UserDefaults.standard.set(true, forKey: didOnboardKey)
    }

    func clearAll() {
        transactions = []
        save()
    }

    /// Wipes local + iCloud backup state and
    /// returns the app to the launch lookup → onboarding flow.
    @MainActor
    func resetToFirstLaunch() async {
        // Show the launch splash immediately while wipe + cloud settle.
        isLaunchCloudResolved = false
        hasCompletedOnboarding = false
        UserDefaults.standard.set(false, forKey: didOnboardKey)

        // Prevent intermediate saves from pushing a half-wiped snapshot or
        // restoring an older backup after the local data is cleared.
        iCloudBackupEnabled = false
        cloudBackupGeneration += 1
        UserDefaults.standard.set(false, forKey: iCloudBackupKey)

        transactions = []
        recurrings = []
        goals = []
        trips = []
        tripModeEnabled = false
        currentTripID = nil
        assets = []
        accounts = []
        accountTransfers = []
        netWorthSnapshots = []
        budgetLimits = [:]
        hiddenExpenseCategories = []
        hiddenIncomeCategories = []
        notifications = []
        notificationSettings = .default

        userName = ""
        userAge = nil
        currencyCode = AppCurrency.regionDefault.code
        appearance = .system
        appFont = .system
        AppTypography.shared.apply(appFont)
        AppTabBarFont.apply(appFont)
        language = .system
        language.persist()
        lockEnabled = false
        showSpendingOnly = false
        dataUpdatedAt = .now

        persistDemoMode(false)
        hasUsedDemo = false
        demoStartedAt = nil
        demoDidExpire = false
        UserDefaults.standard.removeObject(forKey: demoUsedKey)
        UserDefaults.standard.removeObject(forKey: demoStartedAtKey)
#if DEBUG
        debugDemoUnlimited = false
        UserDefaults.standard.removeObject(forKey: debugDemoUnlimitedKey)
#endif

        storageFailure = nil
        replacedByCloudRestore = nil
        SnapshotSafetyNet.discard(.beforeCloudRestore)
        SnapshotSafetyNet.discard(.beforeDemoMode)
        StorageQuarantine.clearAll()
        PockPendingScan.clear()
        _ = PockPendingOpen.consume()

        UserDefaults.standard.set(currencyCode, forKey: currencyKey)
        UserDefaults.standard.set(appearance.rawValue, forKey: appearanceKey)
        UserDefaults.standard.set(appFont.rawValue, forKey: appFontKey)
        UserDefaults.standard.removeObject(forKey: userNameKey)
        UserDefaults.standard.removeObject(forKey: userAgeKey)
        UserDefaults.standard.set(false, forKey: lockEnabledKey)
        UserDefaults.standard.set(false, forKey: showSpendingOnlyKey)
        UserDefaults.standard.removeObject(forKey: "pock.saveSound")
        UserDefaults.standard.removeObject(forKey: "pock.saveSoundStyle")
        UserDefaults.standard.set(dataUpdatedAt, forKey: dataUpdatedAtKey)
        UserDefaults.standard.removeObject(forKey: currentTripIDKey)
        UserDefaults.standard.set(false, forKey: tripModeEnabledKey)
        clearLastCategories()

        save()
        saveRecurrings()
        saveGoals()
        saveTrips()
        saveAssets()
        saveAccounts()
        saveAccountTransfers()
        saveNetWorthSnapshots()
        saveBudgets()
        saveHiddenCategories()
        saveNotificationSettings()
        saveNotifications()
        pendingImmediateNotifications.removeAll()
        syncNotifications(immediate: [])

        MonthlyRecapDismissal.shared.reset()
        AppReviewPrompt.resetForFirstLaunch()

        await CloudBackup.shared.deleteBackups()

        await resolveLaunchCloud()
    }

    var canEnableDemo: Bool {
        currencyCode == "IDR" && !hasUsedDemo && !isDemoMode
    }

    func demoTimeRemaining(now: Date = .now) -> TimeInterval {
#if DEBUG
        if isDemoMode, debugDemoUnlimited { return .greatestFiniteMagnitude }
#endif
        guard isDemoMode, let demoStartedAt else { return 0 }
        let remaining = demoStartedAt.addingTimeInterval(Self.demoDuration).timeIntervalSince(now)
        return max(remaining, 0)
    }

    func demoRemainingCopy(now: Date = .now) -> String {
#if DEBUG
        if isDemoMode, debugDemoUnlimited {
            return L10n.string("Stays on until you turn it off")
        }
#endif
        let remaining = demoTimeRemaining(now: now)
        if remaining <= 0 {
            return L10n.string("Demo preview ended")
        }
        if remaining >= 3600 {
            let hours = max(Int(remaining / 3600), 1)
            if hours == 1 {
                return L10n.string("Ends in 1 hour")
            }
            return L10n.string("Ends in \(hours) hours")
        }
        let minutes = max(Int((remaining / 60).rounded(.up)), 1)
        if minutes == 1 {
            return L10n.string("Ends in 1 minute")
        }
        return L10n.string("Ends in \(minutes) minutes")
    }

    func enableDemoMode(force: Bool = false, allowReuse: Bool = false) {
        guard currencyCode == "IDR" else { return }
#if DEBUG
        let bypassLimit = force
#else
        _ = force
        let bypassLimit = false
#endif
        guard !isDemoMode else { return }
        guard bypassLimit || allowReuse || canEnableDemo else { return }
        if bypassLimit {
#if DEBUG
            debugDemoUnlimited = true
            UserDefaults.standard.set(true, forKey: debugDemoUnlimitedKey)
#endif
        } else {
            hasUsedDemo = true
            demoStartedAt = .now
            persistDemoUsage()
        }
        SnapshotSafetyNet.retain(makeCloudSnapshot(), reason: .beforeDemoMode)
        persistDemoMode(true)
        applyDemoData()
    }

    func disableDemoMode(expired: Bool = false) {
        guard isDemoMode else { return }
        persistDemoMode(false)
        persistDemoUsage()
        if expired {
            demoDidExpire = true
        }
        if restoreUserDataAfterDemo() {
            return
        }
        Task { @MainActor in
            let restored = await CloudBackup.shared.restoreIfNeeded(into: self, force: true)
            if !restored {
                resetFinancialData()
            }
        }
    }

    @discardableResult
    private func restoreUserDataAfterDemo() -> Bool {
        guard let retained = SnapshotSafetyNet.retained(.beforeDemoMode) else {
            return false
        }
        applyCloudSnapshot(retained, retainReplacedLocal: false)
        SnapshotSafetyNet.discard(.beforeDemoMode)
        scheduleCloudBackup(immediate: true)
        return true
    }

    func acknowledgeDemoExpiration() {
        demoDidExpire = false
    }

    func enforceDemoLimit(now: Date = .now) {
#if DEBUG
        if debugDemoUnlimited { return }
#endif
        if isDemoMode {
            hasUsedDemo = true
            if demoStartedAt == nil {
                demoStartedAt = now
                persistDemoUsage()
                return
            }
            if demoTimeRemaining(now: now) <= 0 {
                disableDemoMode(expired: true)
            }
        }
    }

    func exportTransactionsCSV() -> String {
        TransactionCSV.export(transactions)
    }

    func exportBackup() throws -> Data {
        try PockBackupArchive(
            snapshot: makeCloudSnapshot(),
            language: language,
            notifications: notifications
        )
        .encoded()
    }

    @discardableResult
    func importBackup(_ data: Data) throws -> PockBackupArchive {
        var archive = try PockBackupArchive.decode(data)
        // A manual restore is intentional and should become the newest state
        // on this device and in iCloud, rather than being replaced by an older
        // cloud copy on the next sync.
        archive.snapshot.updatedAt = .now
        applyCloudSnapshot(archive.snapshot)

        language = archive.language
        language.persist()

        notifications = archive.notifications.sorted { $0.fireDate > $1.fireDate }
        saveNotifications()
        persistDemoMode(false)
        scheduleCloudBackup(immediate: true)
        return archive
    }

    func importTransactionsCSV(_ text: String, replace: Bool) throws -> (added: Int, updated: Int, skipped: Int) {
        let result = try TransactionCSV.decode(text)
        if replace {
            transactions = result.transactions.sorted { $0.date > $1.date }
            persistDemoMode(false)
            save()
            return (result.transactions.count, 0, result.skipped)
        }

        var added = 0
        var updated = 0
        for item in result.transactions {
            if let index = transactions.firstIndex(where: { $0.id == item.id }) {
                transactions[index] = item
                updated += 1
            } else {
                transactions.append(item)
                added += 1
            }
        }
        transactions.sort { $0.date > $1.date }
        persistDemoMode(false)
        save()
        return (added, updated, result.skipped)
    }

    var activeRecurrings: [RecurringTransaction] {
        recurrings.filter(\.isActive).sorted(by: Self.compareRecurrings)
    }

    var pausedRecurrings: [RecurringTransaction] {
        recurrings.filter { !$0.isActive }.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    var upcomingRecurrings: [RecurringTransaction] {
        Array(activeRecurrings.prefix(3))
    }

    func recurring(id: UUID) -> RecurringTransaction? {
        recurrings.first { $0.id == id }
    }

    func transactions(forRecurring id: UUID) -> [Transaction] {
        transactions
            .filter { $0.recurringID == id }
            .sorted { $0.date > $1.date }
    }

    func addRecurring(_ item: RecurringTransaction) {
        var item = item
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: item.startDate)
        if start <= calendar.startOfDay(for: .now) {
            transactions.insert(item.makeTransaction(on: item.startDate), at: 0)
            item.lastPostedDate = start
        }
        recurrings.insert(item, at: 0)
        save()
        saveRecurrings()
        materializeDueRecurringTransactions()
    }

    func updateRecurring(_ item: RecurringTransaction) {
        guard let index = recurrings.firstIndex(where: { $0.id == item.id }) else { return }
        recurrings[index] = item
        saveRecurrings()
    }

    func deleteRecurring(_ item: RecurringTransaction) {
        recurrings.removeAll { $0.id == item.id }
        saveRecurrings()
    }

    func setRecurringActive(_ item: RecurringTransaction, isActive: Bool) {
        guard let index = recurrings.firstIndex(where: { $0.id == item.id }) else { return }
        recurrings[index].isActive = isActive
        if isActive {
            skipMissedOccurrences(at: index)
            saveRecurrings()
            materializeDueRecurringTransactions()
        } else {
            saveRecurrings()
        }
    }

    func skipNextOccurrence(_ item: RecurringTransaction) {
        guard let index = recurrings.firstIndex(where: { $0.id == item.id }) else { return }
        guard let next = recurrings[index].nextDueDate() else { return }
        recurrings[index].lastPostedDate = Calendar.current.startOfDay(for: next)
        saveRecurrings()
    }

    func materializeDueRecurringTransactions(now: Date = .now) {
        guard !isDemoMode else { return }
        var didChange = false
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)

        for index in recurrings.indices {
            guard recurrings[index].isActive else { continue }
            let dates = recurrings[index].datesToPost(through: today, calendar: calendar)
            guard !dates.isEmpty else { continue }

            let recurringID = recurrings[index].id
            for date in dates where !hasPosted(recurringID, on: date, calendar: calendar) {
                transactions.append(recurrings[index].makeTransaction(on: date))
                didChange = true
            }
            if let last = dates.last {
                recurrings[index].lastPostedDate = last
                didChange = true
            }
        }

        guard didChange else { return }
        transactions.sort { $0.date > $1.date }
        save()
        saveRecurrings()
    }

    private func skipMissedOccurrences(at index: Int) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        guard let latest = recurrings[index].latestOccurrence(before: today, calendar: calendar) else { return }
        let last = recurrings[index].lastPostedDate.map { calendar.startOfDay(for: $0) } ?? .distantPast
        if last < latest {
            recurrings[index].lastPostedDate = latest
        }
    }

    private func hasPosted(_ recurringID: UUID, on day: Date, calendar: Calendar) -> Bool {
        transactions.contains {
            $0.recurringID == recurringID && calendar.isDate($0.date, inSameDayAs: day)
        }
    }

    func addGoal(_ goal: FinancialGoal) {
        goals.insert(goal, at: 0)
        saveGoals()
    }

    func updateGoal(_ goal: FinancialGoal) {
        guard let index = goals.firstIndex(where: { $0.id == goal.id }) else { return }
        goals[index] = goal
        saveGoals()
    }

    func deleteGoal(_ goal: FinancialGoal) {
        goals.removeAll { $0.id == goal.id }
        saveGoals()
    }

    func contribute(to goalID: UUID, amount: Double, note: String = "") {
        guard amount > 0, let index = goals.firstIndex(where: { $0.id == goalID }) else { return }
        goals[index].contributions.insert(
            GoalContribution(amount: amount, note: note),
            at: 0
        )
        saveGoals()
    }

    func withdraw(from goalID: UUID, amount: Double, note: String = "") {
        guard amount > 0, let index = goals.firstIndex(where: { $0.id == goalID }) else { return }
        let capped = min(amount, goals[index].savedAmount)
        guard capped > 0 else { return }
        goals[index].contributions.insert(
            GoalContribution(amount: -capped, note: note),
            at: 0
        )
        saveGoals()
    }

    func goal(id: UUID) -> FinancialGoal? {
        goals.first { $0.id == id }
    }

    var currentTrip: Trip? {
        trip(id: currentTripID)
    }

    var recordingTrip: Trip? {
        tripModeEnabled ? currentTrip : nil
    }

    var isTripModeOn: Bool {
        recordingTrip != nil
    }

    func trip(id: UUID?) -> Trip? {
        guard let id else { return nil }
        return trips.first { $0.id == id }
    }

    func transactions(inTrip id: UUID) -> [Transaction] {
        transactionSummary(tripID: id).items.sorted { $0.date > $1.date }
    }

    func tripExpense(id: UUID) -> Double {
        transactionSummary(tripID: id).expense
    }

    func tripIncome(id: UUID) -> Double {
        transactionSummary(tripID: id).income
    }

    func tripTotal(id: UUID, type: TransactionType, in interval: DateInterval) -> Double {
        total(for: type, in: interval, tripID: id)
    }

    func totalsByTrip(type: TransactionType, in interval: DateInterval) -> [(Trip, Double)] {
        var totals: [UUID: Double] = [:]
        for transaction in transactionSummary(in: interval).items {
            guard transaction.matches(type), let tripID = transaction.tripID else { continue }
            totals[tripID, default: 0] += transaction.amount
        }

        return trips.compactMap { trip in
            let amount = totals[trip.id, default: 0]
            guard amount > 0 else { return nil }
            return (trip, amount)
        }
        .sorted { $0.1 > $1.1 }
    }

    func addTrip(_ trip: Trip, activate: Bool = true) {
        trips.insert(trip, at: 0)
        if activate {
            currentTripID = trip.id
            tripModeEnabled = true
        }
        saveTrips()
    }

    func updateTrip(_ trip: Trip) {
        guard let index = trips.firstIndex(where: { $0.id == trip.id }) else { return }
        trips[index] = trip
        saveTrips()
    }

    func deleteTrip(_ trip: Trip) {
        trips.removeAll { $0.id == trip.id }
        if currentTripID == trip.id {
            currentTripID = trips.first?.id
            if currentTripID == nil {
                tripModeEnabled = false
            }
        }
        var didUntag = false
        for index in transactions.indices where transactions[index].tripID == trip.id {
            transactions[index].tripID = nil
            didUntag = true
        }
        saveTrips()
        if didUntag {
            save()
        }
    }

    func setTripMode(_ enabled: Bool) {
        if enabled {
            if currentTrip == nil {
                currentTripID = trips.first?.id
            }
            tripModeEnabled = currentTrip != nil
        } else {
            tripModeEnabled = false
        }
        saveTrips()
    }

    func selectTrip(_ trip: Trip) {
        currentTripID = trip.id
        tripModeEnabled = true
        saveTrips()
    }

    func resumeTrip(_ trip: Trip) {
        guard let index = trips.firstIndex(where: { $0.id == trip.id }) else { return }
        trips[index].endDate = nil
        currentTripID = trip.id
        tripModeEnabled = true
        saveTrips()
    }

    func isEnded(_ trip: Trip, now: Date = .now) -> Bool {
        guard currentTripID != trip.id, let endDate = trip.endDate else { return false }
        let calendar = Calendar.current
        return calendar.startOfDay(for: endDate) <= calendar.startOfDay(for: now)
    }

    func endTrip(_ trip: Trip) {
        guard let index = trips.firstIndex(where: { $0.id == trip.id }) else { return }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let start = calendar.startOfDay(for: trips[index].startDate)
        trips[index].endDate = max(start, today)
        if currentTripID == trip.id {
            tripModeEnabled = false
            currentTripID = nil
        }
        saveTrips()
    }

    func account(id: UUID?) -> Account? {
        guard let id else { return nil }
        return accounts.first { $0.id == id }
    }

    func accounts(matching filter: AccountFilter) -> [Account] {
        sortedAccounts.filter { filter.matches($0) }
    }

    func addAccount(_ account: Account) {
        var next = account
        if next.isMain {
            clearMainFlags()
        } else if accounts.isEmpty {
            next.isMain = true
        }
        accounts.insert(next, at: 0)
        saveAccounts()
        captureNetWorthSnapshot()
    }

    func updateAccount(_ account: Account) {
        guard let index = accounts.firstIndex(where: { $0.id == account.id }) else { return }
        var next = account
        if next.isMain {
            clearMainFlags(except: next.id)
        }
        next.updatedAt = .now
        accounts[index] = next
        saveAccounts()
        captureNetWorthSnapshot()
    }

    func deleteAccount(_ account: Account) {
        accounts.removeAll { $0.id == account.id }
        accountTransfers.removeAll {
            $0.fromAccountID == account.id || $0.toAccountID == account.id
        }
        // Keep historical transaction metadata; just clear the link.
        for index in transactions.indices where transactions[index].accountID == account.id {
            transactions[index].accountID = nil
        }
        if !accounts.contains(where: \.isMain), !accounts.isEmpty {
            accounts[0].isMain = true
        }
        save()
        saveAccounts()
        saveAccountTransfers()
        captureNetWorthSnapshot()
    }

    func setMainAccount(_ account: Account) {
        guard let index = accounts.firstIndex(where: { $0.id == account.id }) else { return }
        clearMainFlags()
        accounts[index].isMain = true
        accounts[index].updatedAt = .now
        saveAccounts()
    }

    func adjustAccountBalance(_ account: Account, to newBalance: Double) {
        guard let index = accounts.firstIndex(where: { $0.id == account.id }) else { return }
        accounts[index].balance = newBalance
        accounts[index].updatedAt = .now
        saveAccounts()
        captureNetWorthSnapshot()
    }

    func transfer(
        from fromAccount: Account,
        to toAccount: Account,
        amount: Double,
        date: Date = .now,
        note: String = ""
    ) {
        guard amount > 0,
              let fromIndex = accounts.firstIndex(where: { $0.id == fromAccount.id }),
              let toIndex = accounts.firstIndex(where: { $0.id == toAccount.id }),
              fromAccount.id != toAccount.id
        else { return }

        accounts[fromIndex].balance -= amount
        accounts[fromIndex].updatedAt = .now
        accounts[toIndex].balance += amount
        accounts[toIndex].updatedAt = .now

        let transfer = AccountTransfer(
            fromAccountID: fromAccount.id,
            toAccountID: toAccount.id,
            amount: amount,
            date: date,
            note: note
        )
        accountTransfers.insert(transfer, at: 0)
        saveAccounts()
        saveAccountTransfers()
        // Transfers move value between accounts — Net Worth unchanged unless
        // include flags differ; still refresh snapshot for history continuity.
        captureNetWorthSnapshot()
    }

    /// Signed effect of a transaction on its linked account balance.
    /// Liabilities grow with spending and shrink with payments/income.
    private func applyAccountEffect(for transaction: Transaction, sign: Double) {
        guard let accountID = transaction.accountID,
              let index = accounts.firstIndex(where: { $0.id == accountID })
        else { return }

        let delta: Double
        switch transaction.type {
        case .income:
            delta = transaction.amount
        case .expense:
            delta = -transaction.amount
        }

        var effect = delta * sign
        if accounts[index].isLiability {
            effect = -effect
        }
        accounts[index].balance += effect
        accounts[index].updatedAt = .now
    }

    private func clearMainFlags(except keepID: UUID? = nil) {
        for index in accounts.indices {
            if accounts[index].id == keepID { continue }
            accounts[index].isMain = false
        }
    }

    func addAsset(_ asset: NetWorthAsset) {
        assets.insert(asset, at: 0)
        saveAssets()
        captureNetWorthSnapshot()
    }

    func updateAsset(_ asset: NetWorthAsset) {
        guard let index = assets.firstIndex(where: { $0.id == asset.id }) else { return }
        assets[index] = asset
        saveAssets()
        captureNetWorthSnapshot()
    }

    func deleteAsset(_ asset: NetWorthAsset) {
        assets.removeAll { $0.id == asset.id }
        saveAssets()
        captureNetWorthSnapshot()
    }

    func asset(id: UUID) -> NetWorthAsset? {
        assets.first { $0.id == id }
    }

    func netWorth(on date: Date, calendar: Calendar = .current) -> Double {
        let day = calendar.startOfDay(for: date)
        let today = calendar.startOfDay(for: .now)
        if day >= today {
            return netWorth
        }
        if let index = latestSnapshotIndex(onOrBefore: day, calendar: calendar) {
            return netWorthSnapshots[index].value
        }
        return reconstructedNetWorth(on: day, calendar: calendar)
    }

    func netWorthHistory(in interval: DateInterval, calendar: Calendar = .current) -> [NetWorthChartPoint] {
        let today = calendar.startOfDay(for: .now)
        let intervalEndDay = calendar.startOfDay(for: interval.end.addingTimeInterval(-0.001))
        let end = min(today, max(intervalEndDay, calendar.startOfDay(for: interval.start)))
        var start = calendar.startOfDay(for: interval.start)
        if let firstData = netWorthHistoryStart {
            start = min(end, max(start, firstData))
        }

        let cacheKey = NetWorthHistoryCacheKey(
            start: start,
            end: end,
            snapshotCount: netWorthSnapshots.count,
            lastSnapshotValue: netWorthSnapshots.last?.value ?? 0,
            lastSnapshotDate: netWorthSnapshots.last?.date.timeIntervalSinceReferenceDate ?? 0,
            netWorth: netWorth
        )
        if let cached = netWorthHistoryCache, cached.key == cacheKey {
            return cached.points
        }

        let sorted = netWorthSnapshots
        var snapshotIndex = latestSnapshotIndex(onOrBefore: start, calendar: calendar) ?? -1
        var currentValue = snapshotIndex >= 0
            ? sorted[snapshotIndex].value
            : reconstructedNetWorth(on: start, calendar: calendar)

        func advance(to day: Date) {
            while snapshotIndex + 1 < sorted.count {
                let snapDay = calendar.startOfDay(for: sorted[snapshotIndex + 1].date)
                if snapDay <= day {
                    snapshotIndex += 1
                    currentValue = sorted[snapshotIndex].value
                } else {
                    break
                }
            }
        }

        func point(on day: Date) -> NetWorthChartPoint {
            advance(to: day)
            let value = day >= today ? netWorth : currentValue
            return NetWorthChartPoint(date: day, value: value)
        }

        var days: [Date] = [start]
        var seen: Set<Date> = [start]
        if let firstRelevant = sorted.firstIndex(where: {
            calendar.startOfDay(for: $0.date) > start
        }) {
            for index in firstRelevant..<sorted.count {
                let day = calendar.startOfDay(for: sorted[index].date)
                if day > end { break }
                if seen.insert(day).inserted {
                    days.append(day)
                }
            }
        }
        if seen.insert(end).inserted {
            days.append(end)
        }

        let raw = days.map(point(on:))
        let points = compactedNetWorthPoints(raw, calendar: calendar)
        netWorthHistoryCache = (cacheKey, points)
        return points
    }

    private func latestSnapshotIndex(onOrBefore day: Date, calendar: Calendar) -> Int? {
        let sorted = netWorthSnapshots
        guard !sorted.isEmpty else { return nil }
        var low = 0
        var high = sorted.count - 1
        var best: Int?
        while low <= high {
            let mid = (low + high) / 2
            let snapDay = calendar.startOfDay(for: sorted[mid].date)
            if snapDay <= day {
                best = mid
                low = mid + 1
            } else {
                high = mid - 1
            }
        }
        return best
    }

    private func compactedNetWorthPoints(
        _ points: [NetWorthChartPoint],
        calendar: Calendar
    ) -> [NetWorthChartPoint] {
        guard points.count > 1 else { return points }

        var compacted: [NetWorthChartPoint] = []
        compacted.reserveCapacity(min(points.count * 2, 160))
        for (index, point) in points.enumerated() {
            let previous = index > 0 ? points[index - 1] : nil
            if let previous, previous.value != point.value {
                if let hold = calendar.date(byAdding: .day, value: -1, to: point.date),
                   hold > previous.date {
                    compacted.append(NetWorthChartPoint(date: hold, value: previous.value))
                }
            }
            compacted.append(point)
        }

        guard compacted.count > 80 else { return compacted }
        let lastIndex = compacted.count - 1
        let stride = max(lastIndex / 79, 1)
        var thinned: [NetWorthChartPoint] = []
        thinned.reserveCapacity(82)
        var index = 0
        while index < compacted.count {
            thinned.append(compacted[index])
            index += stride
        }
        if thinned.last?.date != compacted[lastIndex].date {
            thinned.append(compacted[lastIndex])
        }
        return thinned
    }

    func captureNetWorthSnapshot(at date: Date = .now) {
        if assets.isEmpty, netWorthSnapshots.isEmpty { return }

        let calendar = Calendar.current
        let day = calendar.startOfDay(for: date)
        let value = date >= calendar.startOfDay(for: .now) ? netWorth : reconstructedNetWorth(on: day, calendar: calendar)

        if let index = netWorthSnapshots.firstIndex(where: { calendar.isDate($0.date, inSameDayAs: day) }) {
            if netWorthSnapshots[index].value == value { return }
            netWorthSnapshots[index].value = value
            netWorthSnapshots[index].date = day
        } else {
            netWorthSnapshots.append(NetWorthSnapshot(date: day, value: value))
            netWorthSnapshots.sort { $0.date < $1.date }
        }

        if let cutoff = calendar.date(byAdding: .year, value: -2, to: day) {
            netWorthSnapshots.removeAll { $0.date < cutoff }
        }
        saveNetWorthSnapshots()
    }

    func ensureNetWorthHistory() {
        if netWorthSnapshots.isEmpty, !assets.isEmpty {
            backfillNetWorthSnapshots()
        }
        captureNetWorthSnapshot()
    }

    func setBudget(for category: SpendCategory, limit: Double, period: BudgetPeriod = .monthly) {
        let value = currencyCode == "IDR" ? limit.rounded() : limit
        if value <= 0 {
            budgetLimits.removeValue(forKey: category)
        } else {
            budgetLimits[category] = CategoryBudget(amount: value, period: period)
        }
        saveBudgets()
    }

    func setBudgets(_ limits: [SpendCategory: CategoryBudget]) {
        var sanitized: [SpendCategory: CategoryBudget] = [:]

        for (category, budget) in limits where budget.amount > 0 {
            let value = currencyCode == "IDR" ? budget.amount.rounded() : budget.amount
            sanitized[category] = CategoryBudget(amount: value, period: budget.period)
        }

        budgetLimits = sanitized
        saveBudgets()
    }

    func clearBudget(for category: SpendCategory) {
        budgetLimits.removeValue(forKey: category)
        saveBudgets()
    }

    func spent(for category: SpendCategory, in interval: DateInterval) -> Double {
        transactionSummary(in: interval).categoryTotals[.expense]?[category, default: 0] ?? 0
    }

    func budgetEnvelopes(
        for period: BudgetPeriod,
        around date: Date,
        calendar: Calendar = .current
    ) -> [BudgetEnvelope] {
        let interval = period.interval(containing: date, calendar: calendar)
        let spentByCategory = transactionSummary(in: interval).categoryTotals[.expense] ?? [:]
        return budgetLimits.compactMap { category, budget -> BudgetEnvelope? in
            guard budget.period == period else { return nil }
            return BudgetEnvelope(
                category: category,
                limit: budget.amount,
                spent: spentByCategory[category, default: 0],
                period: budget.period
            )
        }
        .sorted(by: Self.compareEnvelopes)
    }

    /// All envelopes for their own periods, anchored to `date` (used by widgets / notifications).
    func budgetEnvelopes(around date: Date = .now, calendar: Calendar = .current) -> [BudgetEnvelope] {
        BudgetPeriod.allCases.flatMap { budgetEnvelopes(for: $0, around: date, calendar: calendar) }
            .sorted(by: Self.compareEnvelopes)
    }

    func unbudgetedSpending(
        for period: BudgetPeriod,
        around date: Date,
        calendar: Calendar = .current
    ) -> [(SpendCategory, Double)] {
        let interval = period.interval(containing: date, calendar: calendar)
        let budgeted = Set(budgetLimits.keys)
        return expensesByCategory(in: interval).filter { !budgeted.contains($0.0) }
    }

    func totalBudgetSpent(
        for period: BudgetPeriod,
        around date: Date,
        calendar: Calendar = .current
    ) -> Double {
        budgetEnvelopes(for: period, around: date, calendar: calendar).reduce(0) { $0 + $1.spent }
    }

    func totalUnbudgetedSpent(
        for period: BudgetPeriod,
        around date: Date,
        calendar: Calendar = .current
    ) -> Double {
        unbudgetedSpending(for: period, around: date, calendar: calendar).reduce(0) { $0 + $1.1 }
    }

    func balance(in interval: DateInterval) -> Double {
        transactionSummary(in: interval).balance
    }

    func transactions(in interval: DateInterval, tripID: UUID? = nil) -> [Transaction] {
        transactionSummary(in: interval, tripID: tripID).items
    }

    func dayInterval(for date: Date, calendar: Calendar = .current) -> DateInterval {
        calendar.dateInterval(of: .day, for: date)
            ?? DateInterval(start: calendar.startOfDay(for: date), duration: 86_400)
    }

    func transactions(on day: Date, calendar: Calendar = .current, tripID: UUID? = nil) -> [Transaction] {
        transactions(in: dayInterval(for: day, calendar: calendar), tripID: tripID)
            .sorted { $0.date > $1.date }
    }

    func hasManualExpense(on day: Date, calendar: Calendar = .current) -> Bool {
        transactions.contains {
            $0.countsAsSpending
                && $0.recurringID == nil
                && calendar.isDate($0.date, inSameDayAs: day)
        }
    }

    var unreadNotificationCount: Int {
        notifications.filter { !$0.isRead }.count
    }

    func updateNotificationSettings(_ settings: NotificationSettings) {
        notificationSettings = settings
        saveNotificationSettings()
        syncNotifications()
    }

    func markNotificationRead(_ id: String) {
        guard let index = notifications.firstIndex(where: { $0.id == id }) else { return }
        guard !notifications[index].isRead else { return }
        notifications[index].isRead = true
        saveNotifications()
        Task { await NotificationManager.shared.refreshBadge(from: self) }
    }

    func markAllNotificationsRead() {
        guard notifications.contains(where: { !$0.isRead }) else { return }
        for index in notifications.indices {
            notifications[index].isRead = true
        }
        saveNotifications()
        Task { await NotificationManager.shared.refreshBadge(from: self) }
    }

    func deleteNotification(_ item: AppNotification) {
        notifications.removeAll { $0.id == item.id }
        saveNotifications()
        Task { await NotificationManager.shared.refreshBadge(from: self) }
    }

    func recordDeliveredNotification(_ item: AppNotification, markRead: Bool = false) {
        upsertNotification(item, markRead: markRead)
        Task { await NotificationManager.shared.refreshBadge(from: self) }
    }

    func catchUpNotifications(now: Date = .now, calendar: Calendar = .current) {
        let windowStart = calendar.date(byAdding: .hour, value: -48, to: now) ?? now
        var didChange = false

        if notificationSettings.goalRemindersEnabled {
            for goal in goals where !goal.isCompleted {
                guard let deadline = goal.deadline else { continue }
                for kind in GoalReminderKind.allCases {
                    guard let fire = kind.fireDate(deadline: deadline, calendar: calendar) else { continue }
                    guard fire <= now, fire >= windowStart else { continue }
                    let item = AppNotification(
                        id: NotificationIdentifier.goal(goal.id, kind: kind),
                        kind: AppNotificationKind(kind),
                        title: goal.name,
                        remainingAmount: goal.remainingAmount,
                        goalID: goal.id,
                        fireDate: fire
                    )
                    if upsertNotification(item) {
                        didChange = true
                    }
                }
            }
        }

        let todayLogID = NotificationIdentifier.log(on: now, calendar: calendar)
        if notificationSettings.logReminderEnabled {
            if let fire = logReminderFireDate(on: now, calendar: calendar),
               now >= fire,
               !hasManualExpense(on: now, calendar: calendar)
            {
                let item = AppNotification(
                    id: todayLogID,
                    kind: .logReminder,
                    title: L10n.string("Log today's spending"),
                    fireDate: fire
                )
                if upsertNotification(item) {
                    didChange = true
                }
            } else if notifications.contains(where: { $0.id == todayLogID }) {
                notifications.removeAll { $0.id == todayLogID }
                didChange = true
            }
        }

        if notificationSettings.budgetAlertsEnabled {
            _ = evaluateBudgetAlerts(now: now, calendar: calendar)
        }

        let cutoff = calendar.date(byAdding: .day, value: -90, to: now) ?? now
        let activeGoalIDs = Set(goals.map(\.id))
        let beforePrune = notifications.count
        notifications.removeAll { item in
            if item.kind == .logReminder {
                if !notificationSettings.logReminderEnabled { return true }
                return !calendar.isDate(item.fireDate, inSameDayAs: now)
            }
            // Drop legacy bill reminders after the bills feature was removed.
            if item.kind.isBill {
                return true
            }
            if let goalID = item.goalID, !activeGoalIDs.contains(goalID), item.isRead {
                return item.fireDate < cutoff
            }
            return item.isRead && item.fireDate < cutoff
        }
        if notifications.count != beforePrune {
            didChange = true
        }

        if notifications.count > 50 {
            notifications = Array(notifications.sorted { $0.fireDate > $1.fireDate }.prefix(50))
            didChange = true
        } else {
            notifications.sort { $0.fireDate > $1.fireDate }
        }

        if didChange {
            saveNotifications()
        }
    }

    func plannedLocalNotifications(now: Date = .now, calendar: Calendar = .current) -> [PlannedLocalNotification] {
        var planned: [PlannedLocalNotification] = []

        if notificationSettings.goalRemindersEnabled {
            for goal in goals where !goal.isCompleted {
                guard let deadline = goal.deadline else { continue }
                for kind in GoalReminderKind.allCases {
                    guard let fire = kind.fireDate(deadline: deadline, calendar: calendar), fire > now else { continue }
                    planned.append(
                        PlannedLocalNotification(
                            id: NotificationIdentifier.goal(goal.id, kind: kind),
                            kind: AppNotificationKind(kind),
                            title: goalNotificationTitle(goal.name, kind: kind),
                            body: goalNotificationBody(for: goal, kind: kind),
                            remainingAmount: goal.remainingAmount,
                            goalID: goal.id,
                            fireDate: fire,
                            destination: .goal(goal.id)
                        )
                    )
                }
            }
        }

        if notificationSettings.logReminderEnabled {
            // Keep a bounded rolling window so today's reminder can be
            // cancelled after a log without cancelling future days.
            for offset in 0..<60 {
                guard let day = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)) else { continue }
                if offset == 0, hasManualExpense(on: now, calendar: calendar) { continue }
                guard let fire = logReminderFireDate(on: day, calendar: calendar), fire > now else { continue }
                planned.append(
                    PlannedLocalNotification(
                        id: NotificationIdentifier.log(on: day, calendar: calendar),
                        kind: .logReminder,
                        title: L10n.string("Log today's spending"),
                        body: L10n.string("A quick add keeps your budget and insights accurate."),
                        fireDate: fire,
                        destination: .add
                    )
                )
            }
        }

        return Array(planned.sorted { $0.fireDate < $1.fireDate }.prefix(60))
    }

    @discardableResult
    func evaluateBudgetAlerts(
        now: Date = .now,
        calendar: Calendar = .current
    ) -> [PlannedLocalNotification] {
        guard notificationSettings.budgetAlertsEnabled, !applyingCloudSnapshot else { return [] }

        var delivered: [PlannedLocalNotification] = []
        for envelope in budgetEnvelopes(around: now, calendar: calendar) {
            if envelope.isOver {
                if let planned = recordBudgetAlert(envelope, kind: .over, now: now, calendar: calendar) {
                    delivered.append(planned)
                }
            } else if envelope.isNearLimit {
                if let planned = recordBudgetAlert(envelope, kind: .near, now: now, calendar: calendar) {
                    delivered.append(planned)
                }
            }
        }
        return delivered
    }

    private func recordBudgetAlert(
        _ envelope: BudgetEnvelope,
        kind: BudgetAlertKind,
        now: Date,
        calendar: Calendar
    ) -> PlannedLocalNotification? {
        let id = NotificationIdentifier.budget(
            envelope.category,
            around: now,
            period: envelope.period,
            kind: kind,
            calendar: calendar
        )
        guard !notifications.contains(where: { $0.id == id }) else { return nil }

        let remaining = kind == .over ? envelope.spent - envelope.limit : envelope.remaining
        let item = AppNotification(
            id: id,
            kind: kind.notificationKind,
            title: envelope.category.title,
            remainingAmount: remaining,
            category: envelope.category,
            fireDate: now
        )
        _ = upsertNotification(item)

        let amountText = format(remaining)
        let body: String
        switch kind {
        case .near:
            body = envelope.period == .weekly
                ? L10n.string(
                    "You've used 80% of this week's \(envelope.category.title) budget. \(amountText) left."
                )
                : L10n.string(
                    "You've used 80% of this month's \(envelope.category.title) budget. \(amountText) left."
                )
        case .over:
            body = L10n.string("\(envelope.category.title) is over budget by \(amountText).")
        }

        return PlannedLocalNotification(
            id: id,
            kind: kind.notificationKind,
            title: kind == .over
                ? L10n.string("\(envelope.category.title) is over budget")
                : L10n.string("\(envelope.category.title) is at 80%"),
            body: body,
            remainingAmount: remaining,
            category: envelope.category,
            fireDate: now,
            destination: .budget
        )
    }

    func syncNotifications(immediate: [PlannedLocalNotification] = []) {
        for item in immediate {
            pendingImmediateNotifications[item.id] = item
        }
        notificationSyncGeneration += 1
        let generation = notificationSyncGeneration
        let previous = notificationSyncTask
        notificationSyncTask = Task { @MainActor in
            await previous?.value
            guard generation == notificationSyncGeneration else { return }
            await NotificationManager.shared.synchronize(store: self)
            guard generation == notificationSyncGeneration else { return }
            let ready = Array(pendingImmediateNotifications.values)
            pendingImmediateNotifications.removeAll()
            await NotificationManager.shared.deliverImmediate(ready)
        }
    }

    private func logReminderFireDate(on day: Date, calendar: Calendar) -> Date? {
        let start = calendar.startOfDay(for: day)
        return calendar.date(
            bySettingHour: notificationSettings.logReminderHour,
            minute: notificationSettings.logReminderMinute,
            second: 0,
            of: start
        )
    }

    private func goalNotificationTitle(_ name: String, kind: GoalReminderKind) -> String {
        switch kind {
        case .week, .day: name
        case .today: L10n.string("\(name) is due today")
        case .overdue: L10n.string("\(name) is overdue")
        }
    }

    private func goalNotificationBody(for goal: FinancialGoal, kind: GoalReminderKind) -> String {
        let remaining = goal.remainingAmount > 0 ? format(goal.remainingAmount) : nil
        switch kind {
        case .week:
            if let remaining { return L10n.string("7 days left · \(remaining) to go.") }
            return L10n.string("7 days left to reach this goal.")
        case .day:
            if let remaining { return L10n.string("1 day left · \(remaining) to go.") }
            return L10n.string("1 day left to reach this goal.")
        case .today:
            if let remaining { return L10n.string("\(remaining) left to reach this goal.") }
            return L10n.string("Open Pock to add toward this goal.")
        case .overdue:
            if let remaining { return L10n.string("\(remaining) left. Add something today?") }
            return L10n.string("This goal is past its deadline.")
        }
    }

    @discardableResult
    private func upsertNotification(_ item: AppNotification, markRead: Bool = false) -> Bool {
        if let index = notifications.firstIndex(where: { $0.id == item.id }) {
            var updated = notifications[index]
            var changed = false
            if updated.title != item.title {
                updated.title = item.title
                changed = true
            }
            if updated.remainingAmount != item.remainingAmount {
                updated.remainingAmount = item.remainingAmount
                changed = true
            }
            if updated.fireDate != item.fireDate {
                updated.fireDate = item.fireDate
                changed = true
            }
            if markRead, !updated.isRead {
                updated.isRead = true
                changed = true
            }
            guard changed else { return false }
            notifications[index] = updated
            saveNotifications()
            return true
        }

        var item = item
        if markRead { item.isRead = true }
        notifications.insert(item, at: 0)
        notifications.sort { $0.fireDate > $1.fireDate }
        saveNotifications()
        return true
    }

    func totalExpense(on day: Date, calendar: Calendar = .current, tripID: UUID? = nil) -> Double {
        totalExpense(in: dayInterval(for: day, calendar: calendar), tripID: tripID)
    }

    func totalIncome(on day: Date, calendar: Calendar = .current, tripID: UUID? = nil) -> Double {
        totalIncome(in: dayInterval(for: day, calendar: calendar), tripID: tripID)
    }

    func totalIncome(in interval: DateInterval, tripID: UUID? = nil) -> Double {
        transactionSummary(in: interval, tripID: tripID).income
    }

    func totalExpense(in interval: DateInterval, tripID: UUID? = nil) -> Double {
        transactionSummary(in: interval, tripID: tripID).expense
    }

    func total(for type: TransactionType, in interval: DateInterval, tripID: UUID? = nil) -> Double {
        switch type {
        case .income: totalIncome(in: interval, tripID: tripID)
        case .expense: totalExpense(in: interval, tripID: tripID)
        }
    }

    func totalsByCategory(type: TransactionType, in period: DateInterval? = nil, tripID: UUID? = nil) -> [(SpendCategory, Double)] {
        let totals = transactionSummary(in: period, tripID: tripID).categoryTotals[type] ?? [:]
        return totals
            .map { ($0.key, $0.value) }
            .sorted { $0.1 > $1.1 }
    }

    func expensesByCategory(in period: DateInterval? = nil) -> [(SpendCategory, Double)] {
        totalsByCategory(type: .expense, in: period)
    }

    func expenseTotals(in interval: DateInterval, by component: Calendar.Component) -> [(Date, Double)] {
        let calendar = Calendar.current
        var points: [(Date, Double)] = []
        var current = interval.start

        while current < interval.end {
            guard let next = calendar.date(byAdding: component, value: 1, to: current) else { break }
            let bucketEnd = min(next, interval.end)
            let total = transactions
                .filter { $0.countsAsSpending && $0.date >= current && $0.date < bucketEnd }
                .reduce(0) { $0 + $1.amount }
            points.append((current, total))
            current = next
        }

        return points
    }

    private func isInPeriod(_ date: Date, _ interval: DateInterval) -> Bool {
        date >= interval.start && date < interval.end
    }

    private func matchesTrip(_ transaction: Transaction, _ tripID: UUID?) -> Bool {
        guard let tripID else { return true }
        return transaction.tripID == tripID
    }

    private func matches(
        _ transaction: Transaction,
        needle: String,
        queryDigits: String
    ) -> Bool {
        if Self.searchNormalized(transaction.title).contains(needle) { return true }
        if !transaction.note.isEmpty, Self.searchNormalized(transaction.note).contains(needle) {
            return true
        }
        if Self.searchNormalized(transaction.category.title).contains(needle) { return true }
        if Self.searchNormalized(transaction.type.title).contains(needle) { return true }
        if let trip = trip(id: transaction.tripID),
           Self.searchNormalized(trip.name).contains(needle) {
            return true
        }

        let formatted = Self.searchNormalized(format(transaction.amount))
        if formatted.contains(needle) { return true }

        let compact = Self.searchNormalized(compactAxisString(transaction.amount))
        if compact.contains(needle) { return true }

        guard !queryDigits.isEmpty else { return false }
        let amountDigits = Self.searchDigits(AmountDigits.text(from: transaction.amount))
        if amountDigits == queryDigits { return true }
        return queryDigits.count >= 3 && amountDigits.contains(queryDigits)
    }

    private static func searchNormalized(_ string: String) -> String {
        string
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .filter { !$0.isWhitespace }
    }

    private static func searchDigits(_ string: String) -> String {
        string.filter(\.isNumber)
    }

    func format(_ amount: Double, signed: Bool = false) -> String {
        let formatter = currencyFormatter()

        if signed {
            let prefix = amount > 0 ? "+" : ""
            let value = formatter.string(from: NSNumber(value: abs(amount))) ?? "\(amount)"
            if amount < 0 {
                return "-\(value)"
            }
            return "\(prefix)\(value)"
        }

        return formatter.string(from: NSNumber(value: amount)) ?? "\(amount)"
    }

    func display(_ amount: Double, signed: Bool = false) -> String {
        format(amount, signed: signed)
    }

    func compactAxisLabel(_ amount: Double) -> String {
        compactAxisString(amount)
    }

    func compactAxisString(_ amount: Double) -> String {
        let value = abs(amount)
        if value == 0 { return "0" }

        if currencyCode == "IDR" {
            if value >= 1_000_000 {
                return Self.compactNumber(value / 1_000_000) + "jt"
            }
            if value >= 1_000 {
                return Self.compactNumber(value / 1_000) + "k"
            }
            return String(Int(value.rounded()))
        }

        if value >= 1_000_000 {
            return Self.compactNumber(value / 1_000_000) + "M"
        }
        if value >= 1_000 {
            return Self.compactNumber(value / 1_000) + "K"
        }
        return String(Int(value.rounded()))
    }

    private static func compactNumber(_ value: Double) -> String {
        let rounded = (value * 10).rounded() / 10
        if abs(rounded - rounded.rounded()) < 0.05 {
            return String(Int(rounded.rounded()))
        }
        return String(format: "%.1f", rounded)
    }

    private func currencyFormatter() -> NumberFormatter {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currencyCode

        if currencyCode == "IDR" {
            formatter.locale = Locale(identifier: "id_ID")
            formatter.maximumFractionDigits = 0
            formatter.minimumFractionDigits = 0
        } else {
            formatter.maximumFractionDigits = 2
        }

        return formatter
    }

    func formatQuantity(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: currencyCode == "IDR" ? "id_ID" : "en_US_POSIX")
        formatter.maximumFractionDigits = 8
        formatter.minimumFractionDigits = 0
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    private func migrateToIDRIfNeeded() {
        let migrationKey = "pock.migrated.idr"
        guard !UserDefaults.standard.bool(forKey: migrationKey) else { return }
        // Legacy one-time migration already ran for existing installs. Fresh
        // installs keep the region-suggested currency from `load()`.
        UserDefaults.standard.set(true, forKey: migrationKey)
    }

    private func load() {
        if let stored = UserDefaults.standard.string(forKey: currencyKey) {
            currencyCode = stored
        } else {
            currencyCode = AppCurrency.regionDefault.code
            UserDefaults.standard.set(currencyCode, forKey: currencyKey)
        }
        if let raw = UserDefaults.standard.string(forKey: appearanceKey),
           let stored = AppAppearance(rawValue: raw) {
            appearance = stored
        }
        if let raw = UserDefaults.standard.string(forKey: appFontKey),
           let stored = AppFontChoice(rawValue: raw) {
            appFont = stored
        }
        AppTypography.shared.apply(appFont)
        language = AppLanguage.stored
        userName = UserDefaults.standard.string(forKey: userNameKey) ?? ""
        let storedAge = UserDefaults.standard.integer(forKey: userAgeKey)
        userAge = storedAge > 0 ? storedAge : nil
        hasCompletedOnboarding = UserDefaults.standard.bool(forKey: didOnboardKey)
        isDemoMode = UserDefaults.standard.bool(forKey: demoModeKey)
        hasUsedDemo = UserDefaults.standard.bool(forKey: demoUsedKey) || isDemoMode
        demoStartedAt = UserDefaults.standard.object(forKey: demoStartedAtKey) as? Date
#if DEBUG
        debugDemoUnlimited = isDemoMode && UserDefaults.standard.bool(forKey: debugDemoUnlimitedKey)
#endif
        lockEnabled = UserDefaults.standard.bool(forKey: lockEnabledKey)
        showSpendingOnly = UserDefaults.standard.bool(forKey: showSpendingOnlyKey)
        if UserDefaults.standard.object(forKey: iCloudBackupKey) == nil {
            iCloudBackupEnabled = true
        } else {
            iCloudBackupEnabled = UserDefaults.standard.bool(forKey: iCloudBackupKey)
        }
        if let stamp = UserDefaults.standard.object(forKey: dataUpdatedAtKey) as? Date {
            dataUpdatedAt = stamp
        }
        hiddenExpenseCategories = loadHiddenCategories(forKey: hiddenExpenseCategoriesKey)
        hiddenIncomeCategories = loadHiddenCategories(forKey: hiddenIncomeCategoriesKey)

        loadFailures = []

        if let stored = decodeStored([Transaction].self, forKey: transactionsKey, label: "Transactions") {
            transactions = stored
        }

        if let stored = decodeStored([RecurringTransaction].self, forKey: recurringsKey, label: "Bills") {
            recurrings = stored
        }

        if let stored = decodeStored([FinancialGoal].self, forKey: goalsKey, label: "Goals") {
            goals = stored
        }

        if let stored = decodeStored([Trip].self, forKey: tripsKey, label: "Trips") {
            trips = stored
        }
        tripModeEnabled = false
        UserDefaults.standard.set(false, forKey: tripModeEnabledKey)

        if let stored = decodeStored([NetWorthAsset].self, forKey: assetsKey, label: "Assets") {
            assets = stored
        }

        if let stored = decodeStored([Account].self, forKey: accountsKey, label: "Accounts") {
            accounts = stored
        }

        if let stored = decodeStored([AccountTransfer].self, forKey: accountTransfersKey, label: "Account transfers") {
            accountTransfers = stored
        }

        if let stored = decodeStored(
            [NetWorthSnapshot].self,
            forKey: netWorthSnapshotsKey,
            label: "Net worth history"
        ) {
            netWorthSnapshots = stored.sorted { $0.date < $1.date }
        }

        if let stored = decodeStored([SpendCategory: CategoryBudget].self, forKey: budgetLimitsKey, label: "Budgets") {
            budgetLimits = stored
        } else if let legacy = decodeStored([SpendCategory: Double].self, forKey: budgetLimitsKey, label: "Budgets") {
            budgetLimits = legacy.mapValues { CategoryBudget(amount: $0, period: .monthly) }
        }

        if let stored = decodeStored(
            NotificationSettings.self,
            forKey: notificationSettingsKey,
            label: "Reminder settings"
        ) {
            notificationSettings = stored
        }

        if let stored = decodeStored([AppNotification].self, forKey: notificationsKey, label: "Notifications") {
            notifications = stored.sorted { $0.fireDate > $1.fireDate }
        }

        if !loadFailures.isEmpty {
            storageFailure = StorageFailure(items: loadFailures, detectedAt: .now)
        }
    }

    /// Decodes a persisted collection, or records a failure and returns `nil`.
    ///
    /// Deliberately never substitutes an empty value: the caller keeps whatever
    /// it already had, and the recorded failure suspends every write so the
    /// unreadable blob is left intact on disk for an iCloud restore to replace.
    private func decodeStored<T: Decodable>(_ type: T.Type, forKey key: String, label: String) -> T? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            loadFailures.append(
                StorageFailure.Item(
                    key: key,
                    label: label,
                    quarantineURL: StorageQuarantine.store(data, forKey: key)
                )
            )
            return nil
        }
    }

    private func save() {
        guard !isPersistenceSuspended else { return }
        do {
            let data = try JSONEncoder().encode(transactions)
            UserDefaults.standard.set(data, forKey: transactionsKey)
        } catch {
            // Keep in-memory state if persist fails.
        }
        let alerts = evaluateBudgetAlerts()
        syncWidget()
        syncNotifications(immediate: alerts)
        scheduleCloudBackup()
    }

    private func saveRecurrings() {
        guard !isPersistenceSuspended else { return }
        do {
            let data = try JSONEncoder().encode(recurrings)
            UserDefaults.standard.set(data, forKey: recurringsKey)
        } catch {
            // Keep in-memory state if persist fails.
        }
        syncNotifications()
        scheduleCloudBackup()
    }

    private func saveGoals() {
        guard !isPersistenceSuspended else { return }
        do {
            let data = try JSONEncoder().encode(goals)
            UserDefaults.standard.set(data, forKey: goalsKey)
        } catch {
            // Keep in-memory state if persist fails.
        }
        syncWidget()
        syncNotifications()
        scheduleCloudBackup()
    }

    private func saveTrips() {
        guard !isPersistenceSuspended else { return }
        do {
            let data = try JSONEncoder().encode(trips)
            UserDefaults.standard.set(data, forKey: tripsKey)
        } catch {
            // Keep in-memory state if persist fails.
        }
        UserDefaults.standard.set(tripModeEnabled, forKey: tripModeEnabledKey)
        if let currentTripID {
            UserDefaults.standard.set(currentTripID.uuidString, forKey: currentTripIDKey)
        } else {
            UserDefaults.standard.removeObject(forKey: currentTripIDKey)
        }
        syncWidget()
        scheduleCloudBackup()
    }

    private func saveAssets() {
        guard !isPersistenceSuspended else { return }
        do {
            let data = try JSONEncoder().encode(assets)
            UserDefaults.standard.set(data, forKey: assetsKey)
        } catch {
            // Keep in-memory state if persist fails.
        }
        scheduleCloudBackup()
    }

    private func saveAccounts() {
        guard !isPersistenceSuspended else { return }
        do {
            let data = try JSONEncoder().encode(accounts)
            UserDefaults.standard.set(data, forKey: accountsKey)
        } catch {
            // Keep in-memory state if persist fails.
        }
        scheduleCloudBackup()
    }

    private func saveAccountTransfers() {
        guard !isPersistenceSuspended else { return }
        do {
            let data = try JSONEncoder().encode(accountTransfers)
            UserDefaults.standard.set(data, forKey: accountTransfersKey)
        } catch {
            // Keep in-memory state if persist fails.
        }
        scheduleCloudBackup()
    }

    private func saveNetWorthSnapshots() {
        guard !isPersistenceSuspended else { return }
        do {
            let data = try JSONEncoder().encode(netWorthSnapshots)
            UserDefaults.standard.set(data, forKey: netWorthSnapshotsKey)
        } catch {
            // Keep in-memory state if persist fails.
        }
        scheduleCloudBackup()
    }

    private func reconstructedNetWorth(on date: Date, calendar: Calendar) -> Double {
        let day = calendar.startOfDay(for: date)
        let fromAssets = assets.reduce(0.0) { total, asset in
            guard calendar.startOfDay(for: asset.createdAt) <= day else { return total }
            return total + asset.signedValue
        }
        let fromAccounts = accounts.reduce(0.0) { total, account in
            guard account.includeInNetWorth,
                  account.currencyCode == currencyCode,
                  calendar.startOfDay(for: account.createdAt) <= day
            else { return total }
            return total + account.signedNetWorthValue
        }
        return fromAssets + fromAccounts
    }

    private func backfillNetWorthSnapshots() {
        let calendar = Calendar.current
        let days = Set(assets.map { calendar.startOfDay(for: $0.createdAt) })
            .sorted()
        var seeded: [NetWorthSnapshot] = days.map { day in
            NetWorthSnapshot(date: day, value: reconstructedNetWorth(on: day, calendar: calendar))
        }
        let today = calendar.startOfDay(for: .now)
        if seeded.last?.date != today {
            seeded.append(NetWorthSnapshot(date: today, value: netWorth))
        }
        netWorthSnapshots = seeded
        saveNetWorthSnapshots()
    }

    private func saveBudgets() {
        guard !isPersistenceSuspended else { return }
        do {
            let data = try JSONEncoder().encode(budgetLimits)
            UserDefaults.standard.set(data, forKey: budgetLimitsKey)
        } catch {
            // Keep in-memory state if persist fails.
        }
        let alerts = evaluateBudgetAlerts()
        syncWidget()
        syncNotifications(immediate: alerts)
        scheduleCloudBackup()
    }

    private func loadHiddenCategories(forKey key: String) -> Set<SpendCategory> {
        guard let values = UserDefaults.standard.array(forKey: key) as? [String] else { return [] }
        return Set(values.compactMap(SpendCategory.init(rawValue:)))
    }

    private func saveHiddenCategories() {
        guard !isPersistenceSuspended else { return }
        UserDefaults.standard.set(
            hiddenExpenseCategories.map(\.rawValue),
            forKey: hiddenExpenseCategoriesKey
        )
        UserDefaults.standard.set(
            hiddenIncomeCategories.map(\.rawValue),
            forKey: hiddenIncomeCategoriesKey
        )
        scheduleCloudBackup()
    }

    private func saveNotificationSettings() {
        guard !isPersistenceSuspended else { return }
        do {
            let data = try JSONEncoder().encode(notificationSettings)
            UserDefaults.standard.set(data, forKey: notificationSettingsKey)
        } catch {
            // Keep in-memory state if persist fails.
        }
        scheduleCloudBackup()
    }

    private func saveNotifications() {
        guard !isPersistenceSuspended else { return }
        do {
            let data = try JSONEncoder().encode(notifications)
            UserDefaults.standard.set(data, forKey: notificationsKey)
        } catch {
            // Keep in-memory state if persist fails.
        }
    }

    private static func compareRecurrings(_ a: RecurringTransaction, _ b: RecurringTransaction) -> Bool {
        switch (a.nextDueDate(), b.nextDueDate()) {
        case let (first?, second?):
            if first != second { return first < second }
        case (_?, nil):
            return true
        case (nil, _?):
            return false
        default:
            break
        }
        return a.title.localizedCaseInsensitiveCompare(b.title) == .orderedAscending
    }

    private static func compareEnvelopes(_ a: BudgetEnvelope, _ b: BudgetEnvelope) -> Bool {
        if a.isOver != b.isOver { return a.isOver && !b.isOver }
        if a.progress != b.progress { return a.progress > b.progress }
        return a.category.title < b.category.title
    }

    private static func compareGoals(_ a: FinancialGoal, _ b: FinancialGoal) -> Bool {
        switch (a.deadline, b.deadline) {
        case let (first?, second?):
            if first != second { return first < second }
        case (_?, nil):
            return true
        case (nil, _?):
            return false
        default:
            break
        }
        return a.progress > b.progress
    }

    func makeCloudSnapshot() -> PockCloudSnapshot {
        PockCloudSnapshot(
            updatedAt: dataUpdatedAt,
            transactions: transactions,
            recurrings: recurrings,
            goals: goals,
            trips: trips,
            tripModeEnabled: tripModeEnabled,
            currentTripID: currentTripID,
            assets: assets,
            accounts: accounts,
            accountTransfers: accountTransfers,
            netWorthSnapshots: netWorthSnapshots,
            budgetLimits: budgetLimits,
            currencyCode: currencyCode,
            appearance: appearance,
            appFont: appFont,
            hiddenExpenseCategories: hiddenExpenseCategories,
            hiddenIncomeCategories: hiddenIncomeCategories,
            notificationSettings: notificationSettings,
            userName: userName,
            userAge: userAge,
            hasCompletedOnboarding: hasCompletedOnboarding
        )
    }

    func applyCloudSnapshot(_ snapshot: PockCloudSnapshot, retainReplacedLocal: Bool = true) {
        // Resolution is still last-write-wins, so keep whatever this replaces
        // when it would shrink a collection. The losing side stays recoverable
        // instead of being discarded silently.
        if retainReplacedLocal, storageFailure == nil {
            let local = makeCloudSnapshot()
            if snapshot.dropsRecords(comparedTo: local) {
                SnapshotSafetyNet.retain(local, reason: .beforeCloudRestore)
                replacedByCloudRestore = local
            }
        }

        // A successful restore supersedes the unreadable local blobs, so the
        // failure is cleared and persistence resumes with the cloud's data.
        storageFailure = nil

        applyingCloudSnapshot = true
        transactions = snapshot.transactions
        recurrings = snapshot.recurrings
        goals = snapshot.goals
        trips = snapshot.trips ?? []
        tripModeEnabled = false
        currentTripID = snapshot.currentTripID
        assets = snapshot.assets
        accounts = snapshot.accounts ?? []
        accountTransfers = snapshot.accountTransfers ?? []
        netWorthSnapshots = snapshot.netWorthSnapshots.sorted { $0.date < $1.date }
        budgetLimits = snapshot.budgetLimits
        currencyCode = snapshot.currencyCode
        appearance = snapshot.appearance
        if let font = snapshot.appFont {
            appFont = font
            AppTypography.shared.apply(font)
            AppTabBarFont.apply(font)
        }
        hiddenExpenseCategories = snapshot.hiddenExpenseCategories
        hiddenIncomeCategories = snapshot.hiddenIncomeCategories
        notificationSettings = snapshot.notificationSettings
        userName = snapshot.userName
        userAge = snapshot.userAge
        hasCompletedOnboarding = snapshot.hasCompletedOnboarding
        dataUpdatedAt = snapshot.updatedAt
        persistLoadedState()
        applyingCloudSnapshot = false
        syncWidget()
        syncNotifications()
    }

    /// Reinstates the local state that a newer iCloud snapshot replaced, and
    /// pushes it so the restored side becomes the winner everywhere.
    func undoCloudRestore() {
        guard let retained = replacedByCloudRestore
            ?? SnapshotSafetyNet.retained(.beforeCloudRestore)
        else { return }
        applyCloudSnapshot(retained)
        replacedByCloudRestore = nil
        SnapshotSafetyNet.discard(.beforeCloudRestore)
        scheduleCloudBackup(immediate: true)
    }

    func acceptCloudRestore() {
        replacedByCloudRestore = nil
        SnapshotSafetyNet.discard(.beforeCloudRestore)
    }

    /// Resumes persistence after an unreadable read, accepting the loss of the
    /// collections that failed to decode. Only call this from an explicit user
    /// confirmation — it is the point at which the quarantined data stops being
    /// authoritative.
    func discardUnreadableData() {
        guard storageFailure != nil else { return }
        storageFailure = nil
        persistLoadedState()
        saveNotifications()
        syncWidget()
        syncNotifications()
        runLaunchHousekeeping()
    }

    func scheduleCloudBackup(immediate: Bool = false) {
        guard !applyingCloudSnapshot, !isPersistenceSuspended, iCloudBackupEnabled, !isDemoMode else {
            return
        }
        dataUpdatedAt = .now
        UserDefaults.standard.set(dataUpdatedAt, forKey: dataUpdatedAtKey)
        cloudBackupGeneration += 1
        let generation = cloudBackupGeneration
        Task { @MainActor in
            if !immediate {
                try? await Task.sleep(for: .seconds(1.5))
            }
            guard generation == cloudBackupGeneration else { return }
            await CloudBackup.shared.push(from: self)
        }
    }

    private func persistLoadedState() {
        UserDefaults.standard.set(currencyCode, forKey: currencyKey)
        UserDefaults.standard.set(appearance.rawValue, forKey: appearanceKey)
        UserDefaults.standard.set(appFont.rawValue, forKey: appFontKey)
        UserDefaults.standard.set(userName, forKey: userNameKey)
        if let userAge {
            UserDefaults.standard.set(userAge, forKey: userAgeKey)
        }
        UserDefaults.standard.set(hasCompletedOnboarding, forKey: didOnboardKey)
        UserDefaults.standard.set(dataUpdatedAt, forKey: dataUpdatedAtKey)
        save()
        saveRecurrings()
        saveGoals()
        saveTrips()
        saveAssets()
        saveAccounts()
        saveAccountTransfers()
        saveNetWorthSnapshots()
        saveBudgets()
        saveHiddenCategories()
        saveNotificationSettings()
    }

    private func persistDemoMode(_ enabled: Bool) {
        isDemoMode = enabled
        UserDefaults.standard.set(enabled, forKey: demoModeKey)
        if !enabled {
            UserDefaults.standard.removeObject(forKey: demoDataGeneratedAtKey)
        }
#if DEBUG
        if !enabled {
            debugDemoUnlimited = false
            UserDefaults.standard.set(false, forKey: debugDemoUnlimitedKey)
        }
#endif
    }

    private func persistDemoUsage() {
        UserDefaults.standard.set(hasUsedDemo, forKey: demoUsedKey)
        if let demoStartedAt {
            UserDefaults.standard.set(demoStartedAt, forKey: demoStartedAtKey)
        }
    }

    private func resetFinancialData() {
        transactions = []
        recurrings = []
        goals = []
        trips = []
        tripModeEnabled = false
        currentTripID = nil
        assets = []
        accounts = []
        accountTransfers = []
        netWorthSnapshots = []
        budgetLimits = [:]
        hiddenExpenseCategories = []
        hiddenIncomeCategories = []
        notifications = []
        save()
        saveRecurrings()
        saveGoals()
        saveTrips()
        saveAssets()
        saveAccounts()
        saveAccountTransfers()
        saveNetWorthSnapshots()
        saveBudgets()
        saveHiddenCategories()
        saveNotifications()
        syncNotifications()
    }

    private func refreshDemoDataIfNeeded(now: Date = .now) {
        guard isDemoMode, currencyCode == "IDR", !isPersistenceSuspended else { return }
        let generatedAt = UserDefaults.standard.object(forKey: demoDataGeneratedAtKey) as? Date
        guard PockDemoData.needsRefresh(generatedAt: generatedAt, now: now) else { return }
        applyDemoData(now: now)
    }

    private func applyDemoData(now: Date = .now) {
        let snapshot = PockDemoData.make(now: now)
        transactions = snapshot.transactions
        recurrings = snapshot.recurrings
        goals = snapshot.goals
        trips = snapshot.trips
        tripModeEnabled = false
        currentTripID = snapshot.currentTripID
        assets = snapshot.assets
        accounts = snapshot.accounts
        accountTransfers = []
        budgetLimits = snapshot.budgetLimits
        save()
        saveRecurrings()
        saveGoals()
        saveTrips()
        saveAssets()
        saveAccounts()
        saveAccountTransfers()
        saveBudgets()
        seedSampleNetWorthHistory()
        UserDefaults.standard.set(now, forKey: demoDataGeneratedAtKey)
        syncNotifications()
    }

    private func retireLegacyAutoSeedIfNeeded() {
        guard !UserDefaults.standard.bool(forKey: didRetireAutoSeedKey) else { return }
        UserDefaults.standard.set(true, forKey: didRetireAutoSeedKey)
        guard !isDemoMode, looksLikeLegacyAutoSeed() else { return }
        resetFinancialData()
    }

    private func looksLikeLegacyAutoSeed() -> Bool {
        let hasAny = hasFinancialData || !netWorthSnapshots.isEmpty
        guard hasAny else { return false }

        let customTransactions = transactions.contains {
            !PockDemoData.legacyTransactionTitles.contains($0.title)
        }
        let customRecurrings = recurrings.contains {
            !PockDemoData.legacyRecurringTitles.contains($0.title)
        }
        let customGoals = goals.contains {
            !PockDemoData.legacyGoalNames.contains($0.name)
        }
        let customAssets = assets.contains {
            !PockDemoData.legacyAssetNames.contains($0.name)
        }
        let customBudgets = budgetLimits.keys.contains {
            !PockDemoData.legacyBudgetCategories.contains($0)
        }

        return !customTransactions
            && !customRecurrings
            && !customGoals
            && !customAssets
            && !customBudgets
    }

    private func seedSampleNetWorthHistory() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        guard let yearAgo = calendar.date(byAdding: .year, value: -1, to: today) else {
            backfillNetWorthSnapshots()
            return
        }

        var seeded: [NetWorthSnapshot] = []
        var day = yearAgo
        while day < today {
            let base = reconstructedNetWorth(on: day, calendar: calendar)
            seeded.append(NetWorthSnapshot(date: day, value: sampleNetWorthDrift(on: day, around: base)))
            day = calendar.date(byAdding: .weekOfYear, value: 1, to: day) ?? today
        }

        if let recentStart = calendar.date(byAdding: .day, value: -35, to: today) {
            day = recentStart
            while day < today {
                let base = reconstructedNetWorth(on: day, calendar: calendar)
                seeded.append(NetWorthSnapshot(date: day, value: sampleNetWorthDrift(on: day, around: base)))
                day = calendar.date(byAdding: .day, value: 1, to: day) ?? today
            }
        }

        seeded.append(NetWorthSnapshot(date: today, value: netWorth))
        netWorthSnapshots = dedupedNetWorthSnapshots(seeded)
        saveNetWorthSnapshots()
    }

    private func sampleNetWorthDrift(on date: Date, around value: Double) -> Double {
        guard value > 0 else { return value.rounded() }
        let dayNumber = Calendar.current.ordinality(of: .day, in: .era, for: date) ?? 0
        let wobble = sin(Double(dayNumber) * 0.37) * 0.012 + sin(Double(dayNumber) * 0.11) * 0.008
        return (value * (1 + wobble)).rounded()
    }

    private func dedupedNetWorthSnapshots(_ snapshots: [NetWorthSnapshot]) -> [NetWorthSnapshot] {
        let calendar = Calendar.current
        var latestByDay: [Date: NetWorthSnapshot] = [:]
        for snapshot in snapshots.sorted(by: { $0.date < $1.date }) {
            latestByDay[calendar.startOfDay(for: snapshot.date)] = snapshot
        }
        return latestByDay.values.sorted { $0.date < $1.date }
    }
}
