//
//  LockView.swift
//  Pock
//

import SwiftUI

struct LockView: View {
    @Environment(AppLock.self) private var appLock
    @Environment(TransactionStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    @State private var digits = ""
    @State private var isError = false
    @State private var shake = 0
    @State private var status = ""
    @State private var isSubmitting = false
    @State private var showResetPIN = false

    private let chrome: PinPadChrome = .sheet

    var body: some View {
        ZStack {
            AppTheme.background
                .ignoresSafeArea()

            VStack(spacing: 0) {
                BrandLogo(style: .lock)
                    .padding(.top, 8)

                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            Group {
                if appLock.hasPIN {
                    pinUnlock
                } else {
                    biometryButton
                }
            }
        }
        .task {
            appLock.refreshBiometry()
            if scenePhase == .active {
                await promptBiometrics()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task { await promptBiometrics() }
            }
        }
        .sheet(isPresented: $showResetPIN) {
            NavigationStack {
                PinEntryView(kind: .create, chrome: chrome) { pin in
                    guard appLock.setPIN(pin) else { return false }
                    if !store.lockEnabled {
                        store.updateLockEnabled(true)
                    }
                    showResetPIN = false
                    appLock.unlock()
                    return true
                }
                .navigationTitle("New PIN")
                .navigationBarTitleDisplayMode(.inline)
                .sheetCloseButton { showResetPIN = false }
            }
            .sheetPresentation()
        }
    }

    private var biometryButton: some View {
        Button {
            Task { await promptBiometrics() }
        } label: {
            Text(appLock.unlockTitle)
                .font(.app(size: 17, weight: .semibold, relativeTo: .headline))
                .foregroundStyle(AppTheme.onAccent)
                .frame(maxWidth: 280)
                .frame(height: 52)
                .background(AppTheme.accent, in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(appLock.isAuthenticating)
        .opacity(appLock.isAuthenticating ? 0.7 : 1)
        .accessibilityHint("Authenticates to show your balances")
    }

    private var pinUnlock: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            VStack(spacing: 0) {
                Spacer(minLength: 64)

                VStack(spacing: 0) {
                    VStack(spacing: 12) {
                        Text("Enter PIN")
                            .font(.app(size: AppType.hero, weight: .bold, relativeTo: .largeTitle))
                            .foregroundStyle(chrome.title)

                        if !statusText.isEmpty {
                            Text(statusText)
                                .font(.app(size: AppType.title, weight: .medium, relativeTo: .body))
                                .foregroundStyle(isError ? chrome.error : chrome.mutedText)
                                .multilineTextAlignment(.center)
                        }
                    }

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

                    PinPad(
                        chrome: chrome,
                        biometryIcon: appLock.canUseBiometrics ? appLock.biometryIcon : nil,
                        isDisabled: appLock.isPINLockedOut,
                        onDigit: append,
                        onBackspace: backspace,
                        onBiometry: appLock.canUseBiometrics ? { Task { await promptBiometrics() } } : nil
                    )
                    .padding(.horizontal, 20)
                    .padding(.top, 48)
                }

                Spacer(minLength: 24)

                Button {
                    Task { await resetForgottenPIN() }
                } label: {
                    Text("Forgot PIN?")
                        .font(.app(size: AppType.title, weight: .semibold, relativeTo: .body))
                        .foregroundStyle(chrome.mutedText)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .buttonStyle(.plain)
                .disabled(appLock.isAuthenticating)
                .opacity(appLock.isAuthenticating ? 0.7 : 1)
                .accessibilityHint("Reset your PIN using Face ID, Touch ID, or your device passcode")
                .padding(.bottom, 8)
            }
            .appReadableWidth(AppLayout.keypadWidth)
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
                await submit(newValue)
            }
        }
    }

    private var statusText: String {
        if appLock.isPINLockedOut {
            let seconds = max(1, Int(appLock.pinLockoutRemaining.rounded(.up)))
            return L10n.string("Try again in \(seconds)s")
        }
        return status
    }

    private func append(_ digit: Int) {
        guard !appLock.isPINLockedOut, digits.count < PinStore.length else { return }
        if isError {
            isError = false
            status = ""
        }
        digits.append(String(digit))
    }

    private func backspace() {
        guard !digits.isEmpty else { return }
        digits.removeLast()
    }

    private func submit(_ pin: String) async {
        switch appLock.verifyPIN(pin) {
        case .success:
            PinHaptics.success()
            if !reduceMotion {
                try? await Task.sleep(for: .milliseconds(120))
            }
            appLock.unlock()
        case .incorrect:
            isSubmitting = false
            fail(L10n.string("Wrong PIN. Try again."))
        case .lockedOut:
            isSubmitting = false
            fail(statusText)
        }
    }

    private func fail(_ text: String) {
        digits = ""
        isError = true
        status = text
        shake += 1
        PinHaptics.error()
    }

    private func promptBiometrics() async {
        guard appLock.canUseBiometrics || !appLock.hasPIN else { return }
        await appLock.authenticate()
    }

    private func resetForgottenPIN() async {
        let ok = await appLock.authenticateDeviceOwner()
        guard ok else { return }
        digits = ""
        isError = false
        status = ""
        showResetPIN = true
    }
}

#Preview("Face ID") {
    LockView()
        .environment(AppLock(startsLocked: true))
        .environment(TransactionStore())
}
