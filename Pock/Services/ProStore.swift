//
//  ProStore.swift
//  Pock
//

import Foundation
import StoreKit
import SwiftUI
import UIKit

enum ProPlan: String, CaseIterable, Identifiable {
    case monthly
    case annual

    var id: String { rawValue }

    var productID: String {
        switch self {
        case .monthly: "com.pock.id.plus.monthly"
        case .annual: "com.pock.id.plus.annual"
        }
    }

    var title: String {
        switch self {
        case .monthly: L10n.string("Monthly")
        case .annual: L10n.string("Yearly")
        }
    }

    var catalogPrice: Decimal {
        switch self {
        case .monthly: Decimal(string: "1.99") ?? 2
        case .annual: Decimal(string: "14.99") ?? 15
        }
    }

    var catalogPriceText: String {
        catalogPrice.formatted(Self.usdStyle)
    }

    var ctaPeriod: String {
        switch self {
        case .monthly: L10n.string("/month")
        case .annual: L10n.string("/year")
        }
    }

    static let catalogYearlyMonthlyText = (Decimal(string: "1.25") ?? 1)
        .formatted(usdStyle)
    static let catalogSavingsPercent = 37

    static let termsOfUse = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!

    static var productIDs: [String] {
        allCases.map(\.productID)
    }

    private static let usdStyle = Decimal.FormatStyle.Currency(code: "USD")
}

struct ProBenefit: Identifiable {
    let id: String
    let title: String
    let detail: String
    let imageName: String

    static var headline: String { L10n.string("Unlock All Features!") }
    static var subtitle: String { L10n.string("Powerful tools to track your expenses") }

    static var all: [ProBenefit] {
        [
            ProBenefit(
                id: "scan",
                title: L10n.string("Extra receipt scans"),
                detail: L10n.string("\(ProLimit.scans.freeAllowance) free each month, then unlimited."),
                imageName: "settings-scan"
            ),
            ProBenefit(
                id: "room",
                title: L10n.string("More budgets and goals"),
                detail: L10n.string("10 budgets and 3 goals free. Plus removes the limits."),
                imageName: "settings-plus-circle"
            ),
            ProBenefit(
                id: "repeat",
                title: L10n.string("More recurring schedules"),
                detail: L10n.string("\(ProLimit.recurring.freeAllowance) free schedules. Keep every payday."),
                imageName: "settings-refresh"
            ),
            ProBenefit(
                id: "free",
                title: L10n.string("Daily tracking stays free"),
                detail: L10n.string("Logging, backup, lock, and insights don’t go away."),
                imageName: "settings-check-circle"
            )
        ]
    }
}

@Observable
final class ProStore {
    static let shared = ProStore()

    private(set) var isPro = false
    private(set) var activePlan: ProPlan?
    /// Plan scheduled for the next renewal when it differs from `activePlan` (deferred switch).
    private(set) var pendingPlan: ProPlan?
    private(set) var products: [Product] = []
    private(set) var productsLoaded = false
    private(set) var renewalDate: Date?
    private(set) var isPurchasing = false
    private(set) var isRestoring = false
    private(set) var scansUsedThisMonth = 0
    private var preferredHeaderStyle: ProHeaderStyle = .standard
    var headerStyle: ProHeaderStyle {
        let style = preferredHeaderStyle.resolved
        return isPro || style.isFree ? style : .standard
    }
    private(set) var appIcon: AppIconChoice = .standard

    private var entitledIsPro = false
    private var updatesTask: Task<Void, Never>?
    private var didStartUpdates = false
    private var canApplyAppIcon = false

    private let scanMonthKey = "pock.pro.scanMonth"
    private let scanCountKey = "pock.pro.scanCount"
    private let headerStyleKey = "pock.pro.headerStyle"
    private let appIconKey = "pock.pro.appIcon"

#if DEBUG
    private(set) var debugForcePro = false
    private(set) var debugForceLimitsExhausted = false
    private let debugForceProKey = "pock.pro.debugForcePro"
    private let debugForceLimitsExhaustedKey = "pock.pro.debugForceLimitsExhausted"
#endif

    private init() {
        refreshScanUsage()
        if let raw = UserDefaults.standard.string(forKey: headerStyleKey),
           let stored = ProHeaderStyle(rawValue: raw) {
            preferredHeaderStyle = stored.resolved
        }
        if let raw = UserDefaults.standard.string(forKey: appIconKey),
           let stored = AppIconChoice(rawValue: raw) {
            appIcon = stored
        }
#if DEBUG
        debugForcePro = UserDefaults.standard.bool(forKey: debugForceProKey)
        debugForceLimitsExhausted = UserDefaults.standard.bool(forKey: debugForceLimitsExhaustedKey)
        applyProState()
#endif
    }

    func start() async {
        if !didStartUpdates {
            didStartUpdates = true
            updatesTask = Task { await listenForTransactions() }
        }
        await loadProducts()
        await refreshEntitlements()
        refreshScanUsage()
        canApplyAppIcon = true
        try? await applyAppIcon()
    }

    func recordSavedScan() {
        guard !isPro else { return }
        refreshScanUsage()
        let next = scansUsedThisMonth + 1
        UserDefaults.standard.set(next, forKey: scanCountKey)
        scansUsedThisMonth = next
    }

    func refreshScanUsage() {
        let month = currentScanMonthID
        let defaults = UserDefaults.standard
        if defaults.string(forKey: scanMonthKey) != month {
            defaults.set(month, forKey: scanMonthKey)
            defaults.set(0, forKey: scanCountKey)
        }
        scansUsedThisMonth = defaults.integer(forKey: scanCountKey)
    }

    private var currentScanMonthID: String {
        let parts = Calendar.current.dateComponents([.year, .month], from: .now)
        return "\(parts.year ?? 0)-\(parts.month ?? 0)"
    }

    func product(for plan: ProPlan) -> Product? {
        products.first { $0.id == plan.productID }
    }

    var isReadyForPurchase: Bool {
        productsLoaded && products.count == ProPlan.allCases.count
    }

    func displayPrice(for plan: ProPlan) -> String {
        product(for: plan)?.displayPrice ?? plan.catalogPriceText
    }

    func monthlyEquivalent(for plan: ProPlan) -> String? {
        guard plan == .annual else { return nil }
        if let product = product(for: plan) {
            return (product.price / Decimal(12)).formatted(product.priceFormatStyle)
        }
        return ProPlan.catalogYearlyMonthlyText
    }

    func savingsPercent() -> Int {
        guard
            let monthly = product(for: .monthly),
            let annual = product(for: .annual),
            monthly.price > 0
        else {
            return ProPlan.catalogSavingsPercent
        }

        let fullYear = monthly.price * Decimal(12)
        guard fullYear > 0 else { return ProPlan.catalogSavingsPercent }
        let saved = (1 - (annual.price / fullYear)) * 100
        return Int(NSDecimalNumber(decimal: saved).doubleValue.rounded())
    }

    /// Yearly price if paying monthly for 12 months — used as a compare-at strike.
    func yearlyCompareAtPrice() -> String? {
        if let monthly = product(for: .monthly) {
            return (monthly.price * Decimal(12)).formatted(monthly.priceFormatStyle)
        }
        let full = (ProPlan.monthly.catalogPrice * Decimal(12))
            .formatted(Decimal.FormatStyle.Currency(code: "USD"))
        return full
    }

    func periodDetail(for plan: ProPlan) -> String {
        switch plan {
        case .monthly:
            L10n.string("Billed every month")
        case .annual:
            L10n.string("Billed once a year")
        }
    }

    func continueTitle(for plan: ProPlan) -> String {
        L10n.string("Subscribe for \(displayPrice(for: plan))\(plan.ctaPeriod)")
    }

    var membershipDetail: String {
#if DEBUG
        if debugForcePro, activePlan == nil {
            return "Debug unlock"
        }
#endif
        guard let activePlan else { return "Active" }
        let dateText = renewalDate?.formatted(.dateTime.month(.abbreviated).day().year())
        if let pendingPlan, pendingPlan != activePlan, let dateText {
            return L10n.string("\(activePlan.title) · Switches to \(pendingPlan.title) on \(dateText)")
        }
        if let dateText {
            return "\(activePlan.title) · Renews \(dateText)"
        }
        return "\(activePlan.title) plan"
    }

    func setHeaderStyle(_ style: ProHeaderStyle) {
        let style = style.resolved
        guard isPro || style.isFree else { return }
        preferredHeaderStyle = style
        UserDefaults.standard.set(style.rawValue, forKey: headerStyleKey)
    }

    func setAppIcon(_ choice: AppIconChoice) {
        guard isPro || choice == .standard else { return }
        let previous = appIcon
        appIcon = choice
        UserDefaults.standard.set(choice.rawValue, forKey: appIconKey)
        Task {
            do {
                try await applyAppIcon()
            } catch {
                appIcon = previous
                UserDefaults.standard.set(previous.rawValue, forKey: appIconKey)
            }
        }
    }

    @discardableResult
    func applyAppIcon() async throws {
        let desired = (isPro ? appIcon : .standard).alternateIconName
        guard UIApplication.shared.supportsAlternateIcons else { return }
        guard UIApplication.shared.alternateIconName != desired else { return }
        try await UIApplication.shared.setAlternateIconName(desired)
    }

#if DEBUG
    func setDebugForcePro(_ enabled: Bool) {
        debugForcePro = enabled
        UserDefaults.standard.set(enabled, forKey: debugForceProKey)
        if enabled, debugForceLimitsExhausted {
            debugForceLimitsExhausted = false
            UserDefaults.standard.set(false, forKey: debugForceLimitsExhaustedKey)
        }
        applyProState()
    }

    func setDebugForceLimitsExhausted(_ enabled: Bool) {
        debugForceLimitsExhausted = enabled
        UserDefaults.standard.set(enabled, forKey: debugForceLimitsExhaustedKey)
        if enabled, debugForcePro {
            debugForcePro = false
            UserDefaults.standard.set(false, forKey: debugForceProKey)
            applyProState()
        }
    }
#endif

    /// Clears local choices and free-tier counters for a factory reset.
    /// StoreKit entitlements are left untouched.
    func resetForFirstLaunch() {
#if DEBUG
        setDebugForcePro(false)
        setDebugForceLimitsExhausted(false)
#endif
        UserDefaults.standard.removeObject(forKey: scanMonthKey)
        UserDefaults.standard.removeObject(forKey: scanCountKey)
        scansUsedThisMonth = 0
        setHeaderStyle(.standard)
        setAppIcon(.standard)
        refreshScanUsage()
    }

    private func applyProState() {
#if DEBUG
        isPro = debugForcePro || entitledIsPro
#else
        isPro = entitledIsPro
#endif
        guard canApplyAppIcon else { return }
        Task { try? await applyAppIcon() }
    }

    func purchase(_ plan: ProPlan) async throws {
        guard !isPurchasing else { return }
        guard let product = product(for: plan) else {
            throw ProStoreError.productUnavailable
        }

        isPurchasing = true
        defer { isPurchasing = false }

        let result = try await product.purchase()
        switch result {
        case .success(let verification):
            let transaction = try checkVerified(verification)
            await transaction.finish()
            await refreshEntitlements()
            if !isPro {
                throw ProStoreError.notEntitled
            }
        case .userCancelled:
            throw ProStoreError.cancelled
        case .pending:
            throw ProStoreError.pending
        @unknown default:
            throw ProStoreError.unknown
        }
    }

    func restore() async throws {
        guard !isRestoring else { return }
        isRestoring = true
        defer { isRestoring = false }

        try await AppStore.sync()
        await refreshEntitlements()
        if !isPro {
            throw ProStoreError.nothingToRestore
        }
    }

    func manageSubscriptions() async {
        guard let scene = foregroundWindowScene else { return }
        try? await AppStore.showManageSubscriptions(in: scene)
        // Manage Subscriptions can change plan without emitting a new transaction
        // immediately (especially for deferred downgrades). Always re-read state.
        await refreshEntitlements()
    }

    /// Re-check StoreKit entitlements after returning to the foreground.
    func refreshOnForeground() async {
        guard didStartUpdates else { return }
        await refreshEntitlements()
    }

    private func loadProducts() async {
        productsLoaded = false
        do {
            let loaded = try await Product.products(for: ProPlan.productIDs)
            products = ProPlan.allCases.compactMap { plan in
                loaded.first { $0.id == plan.productID }
            }
        } catch {
            products = []
        }
        productsLoaded = true
    }

    func refreshEntitlements() async {
        var matched: ProPlan?
        var latestTransaction: StoreKit.Transaction?

        for await entitlement in StoreKit.Transaction.currentEntitlements {
            guard let transaction = try? checkVerified(entitlement) else { continue }
            guard transaction.revocationDate == nil else { continue }
            guard let plan = ProPlan.allCases.first(where: { $0.productID == transaction.productID }) else {
                continue
            }
            let isNewer = latestTransaction.map { transaction.purchaseDate > $0.purchaseDate } ?? true
            if isNewer {
                matched = plan
                latestTransaction = transaction
            }
        }

        activePlan = matched
        entitledIsPro = matched != nil
        applyProState()
        await refreshRenewalDate(fallback: latestTransaction?.expirationDate)
    }

    private func refreshRenewalDate(fallback: Date?) async {
        pendingPlan = nil
        guard let plan = activePlan, let product = product(for: plan) else {
            renewalDate = fallback
            return
        }
        guard let statuses = try? await product.subscription?.status else {
            renewalDate = fallback
            return
        }

        let activeStates: [Product.SubscriptionInfo.RenewalState] = [
            .subscribed, .inGracePeriod, .inBillingRetryPeriod
        ]
        for status in statuses where activeStates.contains(status.state) {
            if case .verified(let renewal) = status.renewalInfo {
                renewalDate = renewal.renewalDate
                if let preferredID = renewal.autoRenewPreference,
                   let preferred = ProPlan.allCases.first(where: { $0.productID == preferredID }),
                   preferred != plan {
                    pendingPlan = preferred
                }
                return
            }
        }
        renewalDate = fallback
    }

    private func listenForTransactions() async {
        for await update in StoreKit.Transaction.updates {
            if let transaction = try? checkVerified(update) {
                await transaction.finish()
                await refreshEntitlements()
            }
        }
    }

    private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified(_, let error):
            throw error
        case .verified(let value):
            return value
        }
    }

    private var foregroundWindowScene: UIWindowScene? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
    }
}

extension EnvironmentValues {
    @Entry var proStore: ProStore = .shared
}

enum AppIconChoice: String, CaseIterable, Identifiable {
    case standard
    case plus

    var id: String { rawValue }

    var title: String {
        switch self {
        case .standard: L10n.string("Default")
        case .plus: L10n.string("Plus")
        }
    }

    var previewName: String {
        switch self {
        case .standard: "icon-pock"
        case .plus: "icon-pock-plus"
        }
    }

    var alternateIconName: String? {
        switch self {
        case .standard: nil
        case .plus: "AppIconPlus"
        }
    }
}

enum ProStoreError: LocalizedError {
    case productUnavailable
    case cancelled
    case pending
    case notEntitled
    case nothingToRestore
    case unknown

    var errorDescription: String? {
        switch self {
        case .productUnavailable:
            "Subscriptions aren’t available on this device yet. Try again in a moment."
        case .cancelled:
            nil
        case .pending:
            "This purchase is pending approval."
        case .notEntitled:
            "The purchase finished, but Plus isn’t active yet. Try Restore purchases."
        case .nothingToRestore:
            "No Plus subscription is linked to this Apple ID."
        case .unknown:
            "Something went wrong. Try again."
        }
    }
}
