//
//  ProAccess.swift
//  Pock
//

import SwiftUI

enum ProLimit: String, CaseIterable, Identifiable {
    case budgets
    case goals
    case recurring
    case trips
    case assets
    case scans

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .budgets: "Budgets"
        case .goals: "Goals"
        case .recurring: "Recurring schedules"
        case .trips: "Trips"
        case .assets: "Assets"
        case .scans: "Receipt scans / month"
        }
    }

    var unitSingular: String {
        switch self {
        case .budgets: "budget"
        case .goals: "goal"
        case .recurring: "schedule"
        case .trips: "trip"
        case .assets: "asset"
        case .scans: "scan"
        }
    }

    var unitPlural: String {
        switch self {
        case .budgets: "budgets"
        case .goals: "goals"
        case .recurring: "schedules"
        case .trips: "trips"
        case .assets: "assets"
        case .scans: "scans"
        }
    }

    var isMonthly: Bool { self == .scans }

    var freeAllowance: Int {
        switch self {
        case .budgets: 10
        case .goals: 3
        case .recurring: 8
        case .trips: 3
        case .assets: 6
        case .scans: 14
        }
    }
}

enum FreeLimitStatus: Equatable {
    case hidden
    case available(remaining: Int)
    case approaching(remaining: Int)
    case exhausted

    var isExhausted: Bool {
        if case .exhausted = self { return true }
        return false
    }
}

extension ProStore {
    func allows(_ limit: ProLimit, used: Int, demo: Bool) -> Bool {
#if DEBUG
        if debugForceLimitsExhausted { return false }
#endif
        return isPro || demo || used < limit.freeAllowance
    }

    func allowsScan(demo: Bool) -> Bool {
        allows(.scans, used: scansUsedThisMonth, demo: demo)
    }

    func remaining(_ limit: ProLimit, used: Int) -> Int {
#if DEBUG
        if debugForceLimitsExhausted { return 0 }
#endif
        if isPro { return limit.freeAllowance }
        return max(limit.freeAllowance - used, 0)
    }

    /// Progressive: show only when 1 left or exhausted.
    /// `alwaysVisible` (scans): also show while remaining > 1.
    func freeLimitStatus(
        _ limit: ProLimit,
        used: Int,
        demo: Bool,
        alwaysVisible: Bool = false
    ) -> FreeLimitStatus {
        if isPro || demo { return .hidden }
#if DEBUG
        if debugForceLimitsExhausted { return .exhausted }
#endif
        let left = max(limit.freeAllowance - used, 0)
        if left == 0 { return .exhausted }
        if left == 1 { return .approaching(remaining: 1) }
        if alwaysVisible { return .available(remaining: left) }
        return .hidden
    }

    var scansExhausted: Bool {
        freeLimitStatus(.scans, used: scansUsedThisMonth, demo: false, alwaysVisible: true)
            .isExhausted
    }

    var scanAllowanceRemaining: Int {
        remaining(.scans, used: scansUsedThisMonth)
    }

    var scanAllowanceCopy: String {
        if isPro { return L10n.string("Unlimited scans with Plus.") }
        if scansExhausted {
            return "You’ve used this month’s \(ProLimit.scans.freeAllowance) free scans. Upgrade for unlimited."
        }
        let left = scanAllowanceRemaining
        if left == ProLimit.scans.freeAllowance {
            return "\(ProLimit.scans.freeAllowance) free scans this month. Then Plus is unlimited."
        }
        return "\(left) free scan\(left == 1 ? "" : "s") left this month."
    }
}

extension View {
    func upgradeProSheet(_ isPresented: Binding<Bool>) -> some View {
        modifier(UpgradeProSheetModifier(isPresented: isPresented))
    }
}

private struct UpgradeProSheetModifier: ViewModifier {
    @Environment(TransactionStore.self) private var store
    @Binding var isPresented: Bool

    func body(content: Content) -> some View {
        content.background {
            Color.clear
                .frame(width: 0, height: 0)
                .accessibilityHidden(true)
                .sheet(isPresented: $isPresented) {
                    UpgradeProView()
                        .sheetPresentation()
                        .followsAppAppearance(store.appearance)
                }
        }
    }
}
