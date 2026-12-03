//
//  SettingsView.swift
//  Pock
//

import SwiftUI
import StoreKit

struct SettingsView: View {
    @Environment(TransactionStore.self) private var store
    @Environment(AppLock.self) private var appLock
    @Environment(\.proStore) private var proStore
    @Environment(\.colorScheme) private var colorScheme

    @State private var showUpgrade = false
    @State private var showOfferCodeRedemption = false
    @State private var awaitingRedemptionActivation = false
    @State private var showPlusActivated = false
    @State private var showLoadDemoConfirm = false
    @State private var showExitDemoConfirm = false
    @State private var forceDemoEnable = false
    @State private var showPinSetup = false
    @State private var pinGate: LockPinGate?

    private var demoModeBinding: Binding<Bool> {
        Binding(
            get: { store.isDemoMode },
            set: { enabled in
                if enabled == store.isDemoMode { return }
                if enabled {
                    guard store.canEnableDemo else { return }
                    forceDemoEnable = false
                    showLoadDemoConfirm = true
                } else {
                    showExitDemoConfirm = true
                }
            }
        )
    }

    private var lockBinding: Binding<Bool> {
        Binding(
            get: { store.lockEnabled },
            set: { enabled in
                Task { await setLockEnabled(enabled) }
            }
        )
    }

    private func setLockEnabled(_ enabled: Bool) async {
        guard enabled != store.lockEnabled else { return }

        if enabled {
            if appLock.canUseBiometrics {
                let ok = await appLock.authenticate(reason: L10n.string("Turn on lock"))
                if ok {
                    store.updateLockEnabled(true)
                    return
                }
                if appLock.hasPIN {
                    pinGate = .enable
                }
                return
            }
            if appLock.hasPIN {
                pinGate = .enable
            } else {
                showPinSetup = true
            }
            return
        }

        if appLock.canUseBiometrics {
            let ok = await appLock.authenticate(reason: L10n.string("Turn off lock"))
            if ok {
                applyLockEnabled(false)
                return
            }
        }
        if appLock.hasPIN {
            pinGate = .disable
        } else {
            applyLockEnabled(false)
        }
    }

    private func applyLockEnabled(_ enabled: Bool) {
        store.updateLockEnabled(enabled)
        if !enabled {
            appLock.isLocked = false
        }
        pinGate = nil
        showPinSetup = false
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                proCard
                redeemCodeRow
                preferencesSection
                UserDataManagementSection()
                privacySection
                transactionsSection
                advancedSection
                legalSection
#if DEBUG
                developerSection
#endif
                aboutFooter
            }
            .padding(.horizontal, AppLayout.screen)
            .padding(.top, AppLayout.screenTop)
            .padding(.bottom, AppLayout.screenBottom)
            .appReadableWidth()
        }
        .background(AppTheme.background.ignoresSafeArea())
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(AppTheme.background, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(colorScheme, for: .navigationBar)
        .toolbar(.visible, for: .navigationBar)
        .offerCodeRedemption(isPresented: $showOfferCodeRedemption) { _ in
            Task { await refreshAfterRedemption() }
        }
        .onChange(of: showOfferCodeRedemption) { _, isPresented in
            guard !isPresented else { return }
            Task { await refreshAfterRedemption() }
        }
        .onChange(of: proStore.activePlan) { _, _ in
            confirmRedemptionActivation()
        }
        .alert(L10n.string("Pock Plus activated"), isPresented: $showPlusActivated) {
            Button("OK", role: .cancel) {}
        }
        .demoIntroSheet(
            isPresented: $showLoadDemoConfirm,
            replacesExisting: store.hasFinancialData
        ) {
            store.enableDemoMode(force: forceDemoEnable)
        }
        .deleteConfirmSheet(
            "Turn off demo mode?",
            isPresented: $showExitDemoConfirm,
            message: "Removes demo data. Your previous records come back.",
            confirmTitle: "Turn off"
        ) {
            store.disableDemoMode()
        }
        .sheet(isPresented: $showUpgrade) {
            UpgradeProView()
                .sheetPresentation()
                .followsAppAppearance(store.appearance)
        }
        .sheet(isPresented: $showPinSetup) {
            NavigationStack {
                PinEntryView(kind: .create) { pin in
                    guard appLock.setPIN(pin) else { return false }
                    applyLockEnabled(true)
                    return true
                }
                .navigationTitle("Set PIN")
                .navigationBarTitleDisplayMode(.inline)
                .hidesSystemTabBar()
                .sheetCloseButton { showPinSetup = false }
            }
            .sheetPresentation()
            .followsAppAppearance(store.appearance)
        }
        .sheet(item: $pinGate) { gate in
            NavigationStack {
                PinEntryView(kind: .verify) { _ in
                    applyLockEnabled(gate == .enable)
                    return true
                }
                .navigationTitle(gate == .enable ? "Turn on lock" : "Turn off lock")
                .navigationBarTitleDisplayMode(.inline)
                .hidesSystemTabBar()
                .sheetCloseButton { pinGate = nil }
            }
            .sheetPresentation()
            .followsAppAppearance(store.appearance)
        }
        .sensoryFeedback(.selection, trigger: store.isDemoMode)
    }

    private var redeemCodeRow: some View {
        Button {
            awaitingRedemptionActivation = proStore.activePlan == nil
            showOfferCodeRedemption = true
        } label: {
            SettingsRow(title: "Redeem Code", imageName: "settings-ticket")
        }
        .buttonStyle(.plain)
        .appGrouped()
        .disabled(proStore.isPurchasing || proStore.isRestoring || showOfferCodeRedemption)
    }

    private func refreshAfterRedemption() async {
        await proStore.refreshEntitlements()
        confirmRedemptionActivation()
    }

    private func confirmRedemptionActivation() {
        guard awaitingRedemptionActivation,
              !showOfferCodeRedemption,
              proStore.activePlan != nil else { return }
        awaitingRedemptionActivation = false
        showPlusActivated = true
    }

    private var proCard: some View {
        let headerStyle = proStore.isPro ? proStore.headerStyle : ProHeaderStyle.standard
        let shape = RoundedRectangle(cornerRadius: AppLayout.radius, style: .continuous)

        return Button {
            awaitingRedemptionActivation = false
            showUpgrade = true
        } label: {
            HStack(spacing: AppLayout.rowIconSpacing) {
                HStack(alignment: .center, spacing: 1) {
                    Image("BrandLogo")
                        .resizable()
                        .renderingMode(.template)
                        .scaledToFit()
                        .frame(height: 18)
                    BrandPlusMark(color: AppTheme.onAccent, size: 9)
                        .offset(y: -3)
                }
                .foregroundStyle(AppTheme.onAccent)
                .frame(height: 28, alignment: .leading)

                VStack(alignment: .leading, spacing: 3) {
                    Text(proStore.isPro ? "Pock Plus" : "Upgrade to Plus")
                        .font(.app(size: AppType.title, weight: .semibold))
                        .foregroundStyle(AppTheme.headerPrimary)
                    Text(proSubtitle)
                        .font(.app(size: AppType.subhead, weight: .medium))
                        .foregroundStyle(AppTheme.headerMuted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }

                Spacer(minLength: 8)

                if proStore.isPro {
                    AppHeaderStatusCapsule()
                }

                Image(systemName: "chevron.right")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(AppTheme.headerSecondary)
            }
            .padding(.vertical, 16)
            .padding(.horizontal, AppLayout.rowH)
            .background {
                shape
                    .fill(
                        LinearGradient(
                            colors: [headerStyle.top, headerStyle.bottom],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay {
                        shape.strokeBorder(headerStyle.hairline, lineWidth: 1)
                    }
            }
            .clipShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(proStore.isPro ? "Pock Plus" : "Upgrade to Plus")
        .accessibilityValue(proSubtitle)
        .accessibilityHint(proStore.isPro ? "Shows your Plus plan" : "Shows monthly and yearly Plus prices")
    }

    private var proSubtitle: String {
        if proStore.isPro {
            return proStore.membershipDetail
        }
        let yearly = proStore.displayPrice(for: .annual)
        let monthly = proStore.displayPrice(for: .monthly)
        return "From \(monthly)/m · \(yearly)/y"
    }

    private var spendingOnlyBinding: Binding<Bool> {
        Binding(
            get: { store.showSpendingOnly },
            set: { store.updateShowSpendingOnly($0) }
        )
    }

    private var preferencesSection: some View {
        SettingsGroup("Preferences") {
            NavigationLink {
                AppearanceSettingsView()
            } label: {
                SettingsRow(
                    title: "Appearance",
                    imageName: "settings-appearance"
                )
            }
            .buttonStyle(.plain)
            .appRowSeparator(visible: true, inset: 56)

            NavigationLink {
                LanguageSettingsView()
            } label: {
                SettingsRow(
                    title: "Language",
                    imageName: "settings-language",
                    badge: store.language.title
                )
            }
            .buttonStyle(.plain)
            .appRowSeparator(visible: true, inset: 56)

            SettingsRow(
                title: "Currency",
                imageName: "settings-currency",
                badge: store.currencyCode,
                showsChevron: false
            )
            .accessibilityHint("Set during setup and can’t be changed")
            .appRowSeparator(visible: true, inset: 56)

            SettingsRow(
                title: "Show spending only",
                imageName: "settings-shortcut-expense",
                showsChevron: false
            ) {
                Toggle("", isOn: spendingOnlyBinding)
                    .labelsHidden()
                    .tint(AppTheme.accent)
            }
            .accessibilityHint("Home and summaries show spending instead of income and net")
            .appRowSeparator(visible: true, inset: 56)

            NavigationLink {
                NotificationSettingsView()
            } label: {
                SettingsRow(title: "Notifications", imageName: "settings-notifications")
            }
            .buttonStyle(.plain)
            .appRowSeparator(visible: true, inset: 56)

            NavigationLink {
                ShortcutsSettingsView()
            } label: {
                SettingsRow(title: "Siri & Shortcuts", imageName: "settings-shortcuts")
            }
            .buttonStyle(.plain)
        }
        .sensoryFeedback(.selection, trigger: store.showSpendingOnly)
    }

    private var privacySection: some View {
        SettingsGroup("Privacy & Security") {
            SettingsRow(
                title: "App Lock",
                imageName: "settings-lock",
                showsChevron: false
            ) {
                Toggle("", isOn: lockBinding)
                    .labelsHidden()
                    .tint(AppTheme.accent)
            }
            .appRowSeparator(visible: true, inset: 56)

            NavigationLink {
                PinSettingsView()
            } label: {
                SettingsRow(
                    title: "PIN",
                    imageName: "settings-pin",
                    badge: appLock.hasPIN ? L10n.string("On") : nil
                )
            }
            .buttonStyle(.plain)
            // Cloud scan assist toggle hidden for now — labeling uses Apple Intelligence on-device.
        }
    }

    private var transactionsSection: some View {
        SettingsGroup("Transactions") {
            NavigationLink {
                CategoryManagerView()
            } label: {
                SettingsRow(title: "Categories", imageName: "settings-categories")
            }
            .buttonStyle(.plain)
        }
    }

#if DEBUG
    private var debugProBinding: Binding<Bool> {
        Binding(
            get: { proStore.debugForcePro },
            set: { proStore.setDebugForcePro($0) }
        )
    }

    private var debugLimitsExhaustedBinding: Binding<Bool> {
        Binding(
            get: { proStore.debugForceLimitsExhausted },
            set: { proStore.setDebugForceLimitsExhausted($0) }
        )
    }

    private var debugDemoBinding: Binding<Bool> {
        Binding(
            get: { store.isDemoMode },
            set: { enabled in
                if enabled == store.isDemoMode { return }
                if enabled {
                    guard store.currencyCode == "IDR" else { return }
                    forceDemoEnable = true
                    showLoadDemoConfirm = true
                } else {
                    showExitDemoConfirm = true
                }
            }
        )
    }

    private var developerSection: some View {
        SettingsGroup("Developer") {
            SettingsRow(
                title: "Unlock Plus",
                imageName: "settings-crown",
                showsChevron: false
            ) {
                Toggle("", isOn: debugProBinding)
                    .labelsHidden()
                    .tint(AppTheme.accent)
            }
            .appRowSeparator(visible: true, inset: 56)

            SettingsRow(
                title: "Exhaust free limits",
                imageName: "settings-gauge",
                showsChevron: false
            ) {
                Toggle("", isOn: debugLimitsExhaustedBinding)
                    .labelsHidden()
                    .tint(AppTheme.accent)
            }
            .appRowSeparator(visible: true, inset: 56)

            SettingsRow(
                title: "Demo mode",
                imageName: "settings-demo",
                badge: store.debugDemoUnlimited ? L10n.string("Always") : nil,
                showsChevron: false
            ) {
                Toggle("", isOn: debugDemoBinding)
                    .labelsHidden()
                    .tint(AppTheme.accent)
                    .disabled(store.currencyCode != "IDR")
            }
        }
        .sensoryFeedback(.selection, trigger: proStore.debugForcePro)
        .sensoryFeedback(.selection, trigger: proStore.debugForceLimitsExhausted)
    }
#endif

    private var advancedSection: some View {
        SettingsGroup("Advanced") {
            if store.currencyCode == "IDR" {
                SettingsRow(
                    title: "Demo mode",
                    imageName: "settings-demo",
                    badge: store.hasUsedDemo && !store.isDemoMode ? L10n.string("Used") : nil,
                    showsChevron: false
                ) {
                    Toggle("", isOn: demoModeBinding)
                        .labelsHidden()
                        .tint(AppTheme.accent)
                        .disabled(!store.isDemoMode && !store.canEnableDemo)
                }
            }
        }
    }

    private var legalSection: some View {
        SettingsGroup("Legal") {
            NavigationLink {
                LegalWebView(page: .privacyPolicy)
            } label: {
                SettingsRow(title: "Privacy Policy", imageName: "settings-privacy")
            }
            .buttonStyle(.plain)
            .appRowSeparator(visible: true, inset: 56)

            NavigationLink {
                LegalWebView(page: .termsOfUse)
            } label: {
                SettingsRow(title: "Terms of Use", imageName: "settings-terms")
            }
            .buttonStyle(.plain)
        }
    }

    private var aboutFooter: some View {
        Text("\(Brand.name) · \(appVersion)")
            .font(.app(size: AppType.caption, weight: .medium))
            .foregroundStyle(AppTheme.textSecondary)
            .frame(maxWidth: .infinity)
            .padding(.top, 16)
    }

    private var appVersion: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.1"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "\(version) (\(build))"
    }

}

private enum LockPinGate: String, Identifiable {
    case enable
    case disable

    var id: String { rawValue }
}
