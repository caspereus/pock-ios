//
//  OnboardingView.swift
//  Pock
//

import SwiftUI

/// First-run setup after iCloud lookup: currency + optional reminders on one screen.
struct OnboardingView: View {
    @Environment(TransactionStore.self) private var store
    @Environment(NotificationManager.self) private var notifications
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var showsPicker = false
    @State private var wantsNotifications = true
    @State private var isFinishing = false

    private var selected: AppCurrency {
        AppCurrency.named(store.currencyCode)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                VStack(spacing: 10) {
                    BrandLogo(style: .splash, color: AppTheme.accent)
                        .padding(.bottom, 12)

                    Text("Select your currency")
                        .font(.app(size: 28, weight: .bold, relativeTo: .title))
                        .foregroundStyle(AppTheme.textPrimary)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 28)
                .padding(.top, 36)

                AppGrouped {
                    Button {
                        showsPicker = true
                    } label: {
                        currencyRow
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Opens currency picker")

                    if showsNotificationToggle {
                        Divider()
                            .padding(.leading, AppLayout.rowH)

                        Toggle(isOn: $wantsNotifications) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Money reminders")
                                    .font(.app(size: AppType.title, weight: .medium, relativeTo: .body))
                                    .foregroundStyle(AppTheme.textPrimary)

                                Text("Goals and budget alerts")
                                    .font(.app(size: AppType.subhead, weight: .medium, relativeTo: .footnote))
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                        }
                        .tint(AppTheme.accent)
                        .padding(.vertical, 14)
                        .padding(.horizontal, AppLayout.rowH)
                        .accessibilityHint("Optional. Change anytime in Settings.")
                    }
                }
                .padding(.horizontal, 28)
                .padding(.top, 36)

                Spacer(minLength: 16)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(AppTheme.background.ignoresSafeArea())
            .appReadableWidth()
            .safeAreaInset(edge: .bottom, spacing: 0) {
                bottomButton
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showsPicker) {
                NavigationStack {
                    CurrencySettingsView()
                        .sheetCloseButton { showsPicker = false }
                }
                .sheetPresentation()
            }
            .task {
                await notifications.refreshPermission()
                if notifications.permission == .authorized {
                    wantsNotifications = true
                }
            }
        }
    }

    private var showsNotificationToggle: Bool {
        notifications.permission != .denied
    }

    private var currencyRow: some View {
        HStack(spacing: AppLayout.rowIconSpacing) {
            Text(selected.flagEmoji)
                .font(.system(size: 28))
                .frame(width: AppLayout.rowIcon, height: AppLayout.rowIcon)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(selected.name)
                    .font(.app(size: AppType.title, weight: .medium, relativeTo: .body))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                Text(selected.code)
                    .font(.app(size: AppType.subhead, weight: .medium, relativeTo: .footnote))
                    .foregroundStyle(AppTheme.textSecondary)
            }

            Spacer(minLength: 8)

            Text("Change")
                .font(.app(size: AppType.footnote, weight: .semibold, relativeTo: .footnote))
                .foregroundStyle(AppTheme.accent)

            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(AppTheme.textSecondary.opacity(0.45))
        }
        .padding(.vertical, 14)
        .padding(.horizontal, AppLayout.rowH)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(selected.name), \(selected.code)")
        .accessibilityAddTraits(.isButton)
    }

    private var bottomButton: some View {
        Button {
            Task { await finish() }
        } label: {
            Text("Continue")
                .font(.app(size: 17, weight: .semibold, relativeTo: .headline))
                .foregroundStyle(AppTheme.onAccent)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 56)
                .background(AppTheme.accent, in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(isFinishing)
        .padding(.horizontal, 28)
        .padding(.top, 12)
        .padding(.bottom, 10)
        .appReadableWidth()
        .background(AppTheme.background)
        .accessibilityHint(continueHint)
    }

    private var continueHint: String {
        if showsNotificationToggle, wantsNotifications {
            return "Asks for notifications, then opens Pock"
        }
        return "Continues with \(selected.code)"
    }

    private func finish() async {
        guard !isFinishing else { return }
        isFinishing = true

        if showsNotificationToggle, wantsNotifications {
            let granted = await notifications.requestAuthorization()
            if granted {
                store.syncNotifications()
            }
        }

        withAnimation(reduceMotion ? .easeOut(duration: 0.16) : .easeOut(duration: 0.38)) {
            store.completeOnboarding(name: "", age: nil)
        }
    }
}

#Preview {
    OnboardingView()
        .environment(TransactionStore())
        .environment(NotificationManager.shared)
}
