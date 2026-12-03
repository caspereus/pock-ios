//
//  AppLock.swift
//  Pock
//

import Foundation
import LocalAuthentication
import Observation
import SwiftUI

enum PinVerifyResult {
    case success
    case incorrect
    case lockedOut(TimeInterval)
}

@Observable
final class AppLock {
    var isLocked: Bool
    var isAuthenticating = false
    var hasPIN: Bool
    var canUseBiometrics = false

    var biometryTitle: String {
        switch biometry {
        case .faceID: "Face ID"
        case .touchID: "Touch ID"
        case .opticID: "Optic ID"
        default: "Passcode"
        }
    }

    var biometryIcon: AppIconName {
        switch biometry {
        case .faceID: .faceId
        case .touchID: .fingerprint
        case .opticID: .faceId
        default: .lock
        }
    }

    var unlockTitle: String {
        L10n.string("Unlock with \(biometryTitle)")
    }

    var isPINLockedOut: Bool {
        pinLockoutRemaining > 0
    }

    var pinLockoutRemaining: TimeInterval {
        max(0, lockoutUntil?.timeIntervalSinceNow ?? 0)
    }

    private var biometry: LABiometryType = .none
    private var failedPINAttempts: Int
    private var lockoutUntil: Date?
    private let attemptsKey = "pock.lock.pinAttempts"
    private let lockoutKey = "pock.lock.pinLockout"

    init(startsLocked: Bool) {
        isLocked = startsLocked
        hasPIN = PinStore.hasPIN
        failedPINAttempts = UserDefaults.standard.integer(forKey: attemptsKey)
        lockoutUntil = UserDefaults.standard.object(forKey: lockoutKey) as? Date
        refreshBiometry()
    }

    func lock() {
        var transaction = SwiftUI.Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            isLocked = true
        }
    }

    func unlock() {
        isLocked = false
    }

    @discardableResult
    func authenticate(reason: String = L10n.string("Unlock Pock")) async -> Bool {
        guard !isAuthenticating else { return false }
        isAuthenticating = true
        defer { isAuthenticating = false }

        let context = LAContext()
        context.localizedCancelTitle = "Cancel"
        if hasPIN {
            context.localizedFallbackTitle = ""
        }

        var error: NSError?
        let policy = authenticationPolicy
        guard context.canEvaluatePolicy(policy, error: &error) else {
            return false
        }
        biometry = context.biometryType
        canUseBiometrics = context.biometryType != .none
            && context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)

        do {
            let ok = try await context.evaluatePolicy(policy, localizedReason: reason)
            if ok {
                clearPINFailures()
                unlock()
            }
            return ok
        } catch {
            return false
        }
    }

    /// Confirms device ownership (biometrics or device passcode) without unlocking the app.
    /// Used to reset a forgotten Pock PIN.
    @discardableResult
    func authenticateDeviceOwner(
        reason: String = L10n.string("Confirm it’s you to reset your Pock PIN")
    ) async -> Bool {
        guard !isAuthenticating else { return false }
        isAuthenticating = true
        defer { isAuthenticating = false }

        let context = LAContext()
        context.localizedCancelTitle = "Cancel"

        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            return false
        }

        do {
            let ok = try await context.evaluatePolicy(
                .deviceOwnerAuthentication,
                localizedReason: reason
            )
            if ok {
                clearPINFailures()
            }
            return ok
        } catch {
            return false
        }
    }

    func refreshBiometry() {
        let context = LAContext()
        var error: NSError?
        canUseBiometrics = context.canEvaluatePolicy(
            .deviceOwnerAuthenticationWithBiometrics,
            error: &error
        )
        biometry = context.biometryType
        hasPIN = PinStore.hasPIN
    }

    @discardableResult
    func setPIN(_ pin: String) -> Bool {
        guard PinStore.save(pin) else { return false }
        hasPIN = true
        clearPINFailures()
        return true
    }

    func removePIN() {
        PinStore.delete()
        hasPIN = false
        clearPINFailures()
    }

    /// Clears PIN, lockout, and lock presentation for a factory reset.
    func resetForFirstLaunch() {
        removePIN()
        isLocked = false
        isAuthenticating = false
    }

    func verifyPIN(_ pin: String) -> PinVerifyResult {
        if let remaining = remainingLockout {
            return .lockedOut(remaining)
        }

        guard PinStore.verify(pin) else {
            registerPINFailure()
            if let remaining = remainingLockout {
                return .lockedOut(remaining)
            }
            return .incorrect
        }

        clearPINFailures()
        return .success
    }

    @discardableResult
    func unlockWithPIN(_ pin: String) -> PinVerifyResult {
        let result = verifyPIN(pin)
        if case .success = result {
            unlock()
        }
        return result
    }

    private var authenticationPolicy: LAPolicy {
        if hasPIN, canUseBiometrics {
            .deviceOwnerAuthenticationWithBiometrics
        } else {
            .deviceOwnerAuthentication
        }
    }

    private var remainingLockout: TimeInterval? {
        guard let lockoutUntil else { return nil }
        let remaining = lockoutUntil.timeIntervalSinceNow
        if remaining <= 0 {
            self.lockoutUntil = nil
            persistLockout()
            return nil
        }
        return remaining
    }

    private func registerPINFailure() {
        failedPINAttempts += 1
        if failedPINAttempts >= 5 {
            let steps = failedPINAttempts - 5
            let seconds = min(30 * pow(2.0, Double(steps)), 300)
            lockoutUntil = Date().addingTimeInterval(seconds)
        }
        persistLockout()
    }

    private func clearPINFailures() {
        failedPINAttempts = 0
        lockoutUntil = nil
        persistLockout()
    }

    private func persistLockout() {
        UserDefaults.standard.set(failedPINAttempts, forKey: attemptsKey)
        if let lockoutUntil {
            UserDefaults.standard.set(lockoutUntil, forKey: lockoutKey)
        } else {
            UserDefaults.standard.removeObject(forKey: lockoutKey)
        }
    }

    static let unlockAnimation = Animation.easeOut(duration: 0.32)
}
