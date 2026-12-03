//
//  UpgradeProView.swift
//  Pock
//

import SwiftUI

struct UpgradeProView: View {
    @Environment(\.proStore) private var proStore
    @Environment(\.dismiss) private var dismiss
    @Environment(TransactionStore.self) private var store

    @State private var selectedPlan: ProPlan = .annual
    @State private var startedAsPro = false
    @State private var messageTitle = ""
    @State private var messageBody = ""
    @State private var showMessage = false
    @State private var purchaseSucceeded = false
    @State private var showPrivacyPolicy = false

    private let sheetFill = Color(red: 0.11, green: 0.11, blue: 0.12)
    private let planIdleFill = Color(red: 0.18, green: 0.18, blue: 0.19)
    private let planSelectedFill = Color(red: 0.22, green: 0.24, blue: 0.28)

    var body: some View {
        NavigationStack {
            Group {
                if proStore.isPro, startedAsPro {
                    membershipContent
                        .padding(.horizontal, AppLayout.screen)
                        .padding(.top, 12)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .appReadableWidth()
                        .background(AppTheme.background.ignoresSafeArea())
                } else {
                    paywallContent
                }
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar {
                if !(proStore.isPro && startedAsPro) {
                    ToolbarItem(placement: .topBarLeading) {
                        closeButton
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        restoreToolbarButton
                    }
                } else {
                    ToolbarItem(placement: .topBarTrailing) {
                        CloseToolbarButton { dismiss() }
                    }
                }
            }
        }
        .sheet(isPresented: $showPrivacyPolicy) {
            NavigationStack {
                PrivacyPolicyView()
                    .sheetCloseButton { showPrivacyPolicy = false }
            }
            .sheetPresentation()
            .followsAppAppearance(store.appearance)
        }
        .followsAppAppearance(store.appearance)
        .sensoryFeedback(.selection, trigger: selectedPlan)
        .sensoryFeedback(.success, trigger: purchaseSucceeded)
        .alert(messageTitle, isPresented: $showMessage) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(messageBody)
        }
        .task {
            startedAsPro = proStore.isPro
            if let active = proStore.activePlan {
                selectedPlan = active
            }
            await proStore.start()
        }
        .onChange(of: proStore.isPro) { _, isPro in
            guard isPro, !startedAsPro else { return }
            purchaseSucceeded.toggle()
            dismiss()
        }
    }

    // MARK: - Chrome

    private var closeButton: some View {
        Button {
            dismiss()
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 13, weight: .bold))
                .frame(width: 32, height: 32)
                .contentShape(Circle())
        }
        .appGlassButton(shape: .circle)
        .accessibilityLabel(L10n.string("Close"))
    }

    private var restoreToolbarButton: some View {
        Button {
            Task { await restore() }
        } label: {
            Group {
                if proStore.isRestoring {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Text(L10n.string("Restore"))
                        .font(.app(size: AppType.footnote, weight: .semibold))
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .contentShape(Capsule())
        }
        .appGlassButton(shape: .capsule)
        .disabled(proStore.isPurchasing || proStore.isRestoring)
        .accessibilityLabel(L10n.string("Restore purchases"))
    }

    // MARK: - Paywall

    private var paywallContent: some View {
        ZStack(alignment: .bottom) {
            AppTheme.splashGradient
                .ignoresSafeArea()

            VStack(spacing: 0) {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 20) {
                        paywallHero
                        benefitList
                    }
                    .padding(.horizontal, AppLayout.screen)
                    .padding(.top, 8)
                    .padding(.bottom, 24)
                    .frame(maxWidth: .infinity)
                    .appReadableWidth()
                }

                pricingSheet
            }
        }
    }

    private var paywallHero: some View {
        VStack(spacing: 10) {
            HStack(alignment: .center, spacing: 2) {
                Image("BrandLogo")
                    .resizable()
                    .renderingMode(.template)
                    .scaledToFit()
                    .frame(height: 44)
                BrandPlusMark(color: .white, size: 22)
                    .offset(y: -6)
            }
            .foregroundStyle(.white)
            .accessibilityHidden(true)

            Text(ProBenefit.headline)
                .font(.app(size: 28, weight: .bold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)

            Text(ProBenefit.subtitle)
                .font(.app(size: AppType.title, weight: .medium))
                .foregroundStyle(AppTheme.headerMuted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Pock Plus. \(ProBenefit.headline). \(ProBenefit.subtitle)")
    }

    private var benefitList: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(ProBenefit.all) { benefit in
                benefitRow(benefit)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 2)
    }

    private func benefitRow(_ benefit: ProBenefit) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(benefit.imageName)
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: 22, height: 22)
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 3) {
                Text(benefit.title)
                    .font(.app(size: AppType.title, weight: .semibold))
                    .foregroundStyle(.white)
                Text(benefit.detail)
                    .font(.app(size: AppType.footnote, weight: .medium))
                    .foregroundStyle(AppTheme.headerSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(benefit.title)
        .accessibilityValue(benefit.detail)
    }

    // MARK: - Pricing sheet

    private var pricingSheet: some View {
        VStack(spacing: 16) {
            planPicker
                .padding(.top, 12)

            purchaseButton

            Text(L10n.string("Cancel anytime"))
                .font(.app(size: AppType.footnote, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.5))
                .frame(maxWidth: .infinity)

            if proStore.productsLoaded && !proStore.isReadyForPurchase {
                Text(L10n.string("Subscriptions are temporarily unavailable. Please try again in a moment."))
                    .font(.app(size: AppType.caption, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.55))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }

            legalLine
        }
        .padding(.horizontal, AppLayout.screen)
        .padding(.top, 18)
        .padding(.bottom, 8)
        .safeAreaPadding(.bottom, 8)
        .frame(maxWidth: .infinity)
        .appReadableWidth()
        .background(
            UnevenRoundedRectangle(
                topLeadingRadius: 28,
                bottomLeadingRadius: 0,
                bottomTrailingRadius: 0,
                topTrailingRadius: 28,
                style: .continuous
            )
            .fill(sheetFill)
            .ignoresSafeArea(edges: .bottom)
        )
    }

    private var planPicker: some View {
        HStack(alignment: .top, spacing: 10) {
            ForEach(ProPlan.allCases) { plan in
                planCard(plan)
            }
        }
        // Room for the Yearly savings badge above the card edge.
        .padding(.top, 10)
    }

    private func planCard(_ plan: ProPlan) -> some View {
        let selected = selectedPlan == plan
        let isBestValue = plan == .annual
        let monthlyEquivalent = proStore.monthlyEquivalent(for: plan)

        return Button {
            selectedPlan = plan
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .top) {
                    Text(plan.title)
                        .font(.app(size: AppType.headline, weight: .semibold))
                        .foregroundStyle(selected ? .white : Color.white.opacity(0.72))

                    Spacer(minLength: 4)

                    selectionMark(selected: selected)
                }

                Text(proStore.displayPrice(for: plan))
                    .font(.app(size: AppType.title, weight: .bold))
                    .foregroundStyle(.white)
                    .minimumScaleFactor(0.75)
                    .lineLimit(1)

                if let monthlyEquivalent {
                    Text(L10n.string("\(monthlyEquivalent)/mo"))
                        .font(.app(size: AppType.caption, weight: .semibold))
                        .foregroundStyle(selected ? AppTheme.accent : Color.white.opacity(0.55))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                } else {
                    Text(proStore.periodDetail(for: plan))
                        .font(.app(size: AppType.caption, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.55))
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if isBestValue, let compareAt = proStore.yearlyCompareAtPrice() {
                    Text(compareAt)
                        .font(.app(size: AppType.caption, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.4))
                        .strikethrough()
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, minHeight: 118, alignment: .topLeading)
            .background(
                selected ? planSelectedFill : planIdleFill,
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(
                        selected ? AppTheme.accent : Color.white.opacity(0.08),
                        lineWidth: selected ? 2 : 1
                    )
            }
            .overlay(alignment: .top) {
                if isBestValue {
                    Text("\(proStore.savingsPercent())% OFF")
                        .font(.app(size: 10, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(AppTheme.accent, in: Capsule())
                        .offset(y: -10)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityLabel(plan.title)
        .accessibilityValue(planAccessibilityValue(for: plan, monthlyEquivalent: monthlyEquivalent))
    }

    private func planAccessibilityValue(for plan: ProPlan, monthlyEquivalent: String?) -> String {
        var parts = [proStore.displayPrice(for: plan)]
        if let monthlyEquivalent {
            parts.append(L10n.string("\(monthlyEquivalent) per month"))
        } else {
            parts.append(proStore.periodDetail(for: plan))
        }
        if plan == .annual {
            parts.append("\(proStore.savingsPercent())% off")
        }
        return parts.joined(separator: ", ")
    }

    private func selectionMark(selected: Bool) -> some View {
        ZStack {
            Circle()
                .strokeBorder(
                    selected ? AppTheme.accent : Color.white.opacity(0.35),
                    lineWidth: 1.5
                )
                .frame(width: 20, height: 20)

            if selected {
                Circle()
                    .fill(AppTheme.accent)
                    .frame(width: 20, height: 20)
                AppIcon(.check)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.white)
            }
        }
        .accessibilityHidden(true)
    }

    private var purchaseButton: some View {
        Button {
            Task { await purchase() }
        } label: {
            Group {
                if proStore.isPurchasing || !proStore.productsLoaded {
                    ProgressView()
                        .tint(.white)
                } else {
                    Text(proStore.continueTitle(for: selectedPlan))
                        .contentTransition(.numericText())
                }
            }
            .font(.app(size: AppType.title, weight: .bold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(AppTheme.accent, in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(proStore.isPurchasing || proStore.isRestoring || !proStore.isReadyForPurchase)
        .opacity(proStore.isPurchasing || proStore.isRestoring || !proStore.isReadyForPurchase ? 0.72 : 1)
        .animation(.easeInOut(duration: 0.2), value: selectedPlan)
        .accessibilityLabel(L10n.string("Subscribe for \(selectedPlan.title)"))
        .accessibilityValue(proStore.displayPrice(for: selectedPlan))
    }

    private var legalLine: some View {
        HStack(spacing: 8) {
            Button(L10n.string("Privacy Policy")) {
                showPrivacyPolicy = true
            }
            Text("·")
                .foregroundStyle(Color.white.opacity(0.35))
            Link(L10n.string("Terms of Use"), destination: ProPlan.termsOfUse)
        }
        .font(.app(size: AppType.caption, weight: .semibold))
        .foregroundStyle(AppTheme.accent.opacity(0.9))
        .frame(maxWidth: .infinity)
    }

    // MARK: - Membership

    private var membershipContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L10n.string("Your plan"))
                .font(.app(size: AppType.footnote, weight: .semibold))
                .foregroundStyle(AppTheme.textSecondary)
                .padding(.horizontal, 4)

            HStack(spacing: AppLayout.rowIconSpacing) {
                HStack(alignment: .center, spacing: 1) {
                    Image("BrandLogo")
                        .resizable()
                        .renderingMode(.template)
                        .scaledToFit()
                        .frame(height: 18)
                    BrandPlusMark(color: AppTheme.accent, size: 9)
                        .offset(y: -3)
                }
                .foregroundStyle(AppTheme.accent)
                .frame(height: 28, alignment: .leading)

                VStack(alignment: .leading, spacing: 3) {
                    Text(proStore.activePlan?.title ?? L10n.string("Plus"))
                        .font(.app(size: AppType.title, weight: .medium))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(proStore.membershipDetail)
                        .font(.app(size: AppType.subhead, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                }

                Spacer(minLength: 8)

                Text(L10n.string("Active"))
                    .font(.app(size: AppType.subhead, weight: .semibold))
                    .foregroundStyle(AppTheme.accent)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(AppTheme.accentSoft, in: Capsule())
            }
            .padding(.vertical, 14)
            .padding(.horizontal, AppLayout.rowH)
            .appOutlined()

            AppGrouped {
                subscriptionAction(
                    title: L10n.string("Manage Subscription"),
                    imageName: "settings-credit-card"
                ) {
                    Task { await proStore.manageSubscriptions() }
                }
                .appRowSeparator(visible: true, inset: AppLayout.separatorInset)

                subscriptionAction(
                    title: L10n.string("Restore Purchases"),
                    imageName: "settings-refresh"
                ) {
                    Task { await restore() }
                }
            }
            .padding(.top, 12)
        }
    }

    private func subscriptionAction(
        title: String,
        imageName: String,
        foreground: Color = AppTheme.textPrimary,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: AppLayout.rowIconSpacing) {
                Image(imageName)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 22, height: 22)
                    .frame(width: AppLayout.rowIcon, height: AppLayout.rowIcon)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.app(size: AppType.title, weight: .medium))
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 15, weight: .semibold))
                    .opacity(0.45)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(foreground)
            .padding(.vertical, 14)
            .padding(.horizontal, AppLayout.rowH)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(proStore.isPurchasing || proStore.isRestoring)
    }

    // MARK: - Actions

    private func purchase() async {
        do {
            try await proStore.purchase(selectedPlan)
        } catch ProStoreError.cancelled {
            return
        } catch {
            presentMessage(title: L10n.string("Couldn’t upgrade"), body: error.localizedDescription)
        }
    }

    private func restore() async {
        do {
            try await proStore.restore()
            if startedAsPro {
                presentMessage(
                    title: L10n.string("Plus is active"),
                    body: L10n.string("This Apple ID already has Pock Plus.")
                )
            }
        } catch ProStoreError.cancelled {
            return
        } catch {
            presentMessage(title: L10n.string("Restore"), body: error.localizedDescription)
        }
    }

    private func presentMessage(title: String, body: String) {
        messageTitle = title
        messageBody = body
        showMessage = true
    }
}

#Preview {
    UpgradeProView()
        .environment(\.proStore, ProStore.shared)
        .environment(TransactionStore.shared)
        .preferredColorScheme(.light)
}
