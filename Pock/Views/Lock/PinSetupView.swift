//
//  PinSetupView.swift
//  Pock
//

import SwiftUI

enum PinEntryKind {
    case create
    case change
    case verify
}

struct PinEntryView: View {
    var kind: PinEntryKind
    var chrome: PinPadChrome = .sheet
    var onSuccess: (String) -> Bool

    @Environment(AppLock.self) private var appLock
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var step = 0
    @State private var digits = ""
    @State private var firstPIN = ""
    @State private var message = ""
    @State private var isError = false
    @State private var shake = 0
    @State private var isSubmitting = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            VStack(spacing: 0) {
                Spacer(minLength: 12)

                VStack(spacing: 12) {
                    Text(title)
                        .font(.app(size: AppType.hero, weight: .bold, relativeTo: .largeTitle))
                        .foregroundStyle(chrome.title)
                        .multilineTextAlignment(.center)

                    Text(subtitle)
                        .font(.app(size: AppType.title, weight: .medium, relativeTo: .body))
                        .foregroundStyle(isError ? chrome.error : chrome.mutedText)
                        .multilineTextAlignment(.center)
                        .frame(minHeight: 44)
                }
                .padding(.horizontal, 24)

                PinDots(
                    filled: digits.count,
                    chrome: chrome,
                    isError: isError
                )
                .padding(.top, 28)
                .offset(x: reduceMotion || shake == 0 ? 0 : (shake.isMultiple(of: 2) ? 10 : -10))
                .animation(
                    reduceMotion ? .easeOut(duration: 0.12) : .spring(response: 0.12, dampingFraction: 0.28),
                    value: shake
                )

                Spacer(minLength: 24)

                PinPad(
                    chrome: chrome,
                    isDisabled: appLock.isPINLockedOut && (kind == .verify || (kind == .change && step == 0)),
                    onDigit: append,
                    onBackspace: backspace
                )
                .padding(.horizontal, 20)
                .padding(.bottom, 16)
                .appReadableWidth(AppLayout.keypadWidth)
            }
        }
        .background {
            if chrome == .sheet {
                AppTheme.background.ignoresSafeArea()
            }
        }
        .onChange(of: digits) { _, newValue in
            guard newValue.count == PinStore.length, !isSubmitting else { return }
            isSubmitting = true
            Task {
                try? await Task.sleep(for: .milliseconds(90))
                guard digits == newValue else {
                    isSubmitting = false
                    return
                }
                submit(newValue)
            }
        }
        .onAppear {
            message = defaultSubtitle
        }
    }

    private var title: String {
        switch (kind, step) {
        case (.create, 0), (.change, 1): L10n.string("Create a PIN")
        case (.create, _), (.change, 2): L10n.string("Confirm PIN")
        case (.change, 0): L10n.string("Enter current PIN")
        case (.verify, _): L10n.string("Enter PIN")
        default: L10n.string("PIN")
        }
    }

    private var subtitle: String {
        if appLock.isPINLockedOut, kind == .verify || (kind == .change && step == 0) {
            return lockoutText
        }
        return message
    }

    private var defaultSubtitle: String {
        switch (kind, step) {
        case (.create, 0), (.change, 1):
            appLock.canUseBiometrics
                ? L10n.string("4 digits. Use this if \(appLock.biometryTitle) isn’t available.")
                : L10n.string("4 digits. You’ll use this to unlock Pock.")
        case (.create, _), (.change, 2):
            L10n.string("Enter the same PIN again.")
        case (.change, 0), (.verify, _):
            L10n.string("Enter your Pock PIN.")
        default:
            ""
        }
    }

    private var lockoutText: String {
        let seconds = max(1, Int(appLock.pinLockoutRemaining.rounded(.up)))
        return L10n.string("Try again in \(seconds)s")
    }

    private func append(_ digit: Int) {
        let gated = kind == .verify || (kind == .change && step == 0)
        guard !gated || !appLock.isPINLockedOut else { return }
        guard digits.count < PinStore.length else { return }
        if isError {
            isError = false
            message = defaultSubtitle
        }
        digits.append(String(digit))
    }

    private func backspace() {
        guard !digits.isEmpty else { return }
        digits.removeLast()
    }

    private func submit(_ pin: String) {
        defer { isSubmitting = false }

        switch (kind, step) {
        case (.create, 0), (.change, 1):
            firstPIN = pin
            step += 1
            digits = ""
            isError = false
            message = defaultSubtitle
        case (.create, _), (.change, 2):
            if pin == firstPIN {
                if onSuccess(pin) {
                    PinHaptics.success()
                } else {
                    fail(L10n.string("Couldn’t save PIN. Try again."))
                    firstPIN = ""
                    step = kind == .change ? 1 : 0
                }
            } else {
                fail(L10n.string("PINs didn’t match. Try again."))
                firstPIN = ""
                step = kind == .change ? 1 : 0
            }
        case (.change, 0), (.verify, _):
            switch appLock.verifyPIN(pin) {
            case .success:
                if kind == .verify {
                    if onSuccess(pin) {
                        PinHaptics.success()
                    } else {
                        fail(L10n.string("Couldn’t complete that action. Try again."))
                    }
                } else {
                    step = 1
                    digits = ""
                    isError = false
                    message = defaultSubtitle
                }
            case .incorrect:
                fail(L10n.string("Wrong PIN. Try again."))
            case .lockedOut:
                fail(lockoutText)
            }
        default:
            digits = ""
        }
    }

    private func fail(_ text: String) {
        digits = ""
        isError = true
        message = text
        shake += 1
        PinHaptics.error()
    }
}

struct PinSettingsView: View {
    @Environment(TransactionStore.self) private var store
    @Environment(AppLock.self) private var appLock
    @Environment(\.dismiss) private var dismiss

    @State private var showRemoveConfirm = false

    var body: some View {
        Group {
            if appLock.hasPIN {
                menu
            } else {
                PinEntryView(kind: .create) { pin in
                    savePIN(pin)
                }
            }
        }
        .navigationTitle(appLock.hasPIN ? "PIN" : "Set PIN")
        .navigationBarTitleDisplayMode(.inline)
        .hidesSystemTabBar()
        .deleteConfirmSheet(
            "Remove PIN?",
            isPresented: $showRemoveConfirm,
            message: "Unlock with \(appLock.biometryTitle) only.",
            confirmTitle: "Remove"
        ) {
            appLock.removePIN()
        }
    }

    private var menu: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                AppGrouped {
                    NavigationLink {
                        PinEntryView(kind: .change) { pin in
                            savePIN(pin)
                        }
                        .navigationTitle("Change PIN")
                        .navigationBarTitleDisplayMode(.inline)
                        .hidesSystemTabBar()
                    } label: {
                        SettingsRow(
                            title: "Change PIN",
                            imageName: AppIconName.number.assetName
                        )
                    }
                    .buttonStyle(.plain)
                    .appRowSeparator(visible: appLock.canUseBiometrics, inset: 56)

                    if appLock.canUseBiometrics {
                        Button {
                            showRemoveConfirm = true
                        } label: {
                            SettingsRow(
                                title: "Remove PIN",
                                imageName: AppIconName.trash.assetName,
                                destructive: true
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, AppLayout.screen)
            .padding(.top, AppLayout.screenTop)
            .padding(.bottom, AppLayout.screenBottom)
            .appReadableWidth()
        }
        .background(AppTheme.background.ignoresSafeArea())
    }

    private func savePIN(_ pin: String) -> Bool {
        guard appLock.setPIN(pin) else { return false }
        if !store.lockEnabled {
            store.updateLockEnabled(true)
        }
        dismiss()
        return true
    }

}

#Preview("Set PIN") {
    NavigationStack {
        PinEntryView(kind: .create) { _ in true }
    }
    .environment(AppLock(startsLocked: false))
}
