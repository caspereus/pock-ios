//
//  StorageRecoveryBanner.swift
//  Pock
//

import SwiftUI

/// Persistent card shown while the store has suspended writes after a failed
/// read. Sits in the home content sheet instead of overlaying the header.
struct StorageRecoveryBanner: View {
    var onRecover: () -> Void

    var body: some View {
        Button(action: onRecover) {
            HStack(spacing: 12) {
                AppIcon(.alertTriangle)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(AppTheme.caution)
                    .frame(width: 28, height: 28)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Saving is paused")
                        .font(.app(size: AppType.headline, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("Some data couldn't be read.")
                        .font(.app(size: AppType.caption, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                Text("Recover")
                    .font(.app(size: AppType.footnote, weight: .semibold))
                    .foregroundStyle(AppTheme.accent)
            }
            .appRow()
            .appGrouped()
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Saving is paused. Some data couldn't be read.")
        .accessibilityHint("Opens options to restore from iCloud or start over")
    }
}

struct StorageRecoverySheet: View {
    let failure: StorageFailure
    let onRestore: () async -> Bool
    let onDiscard: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var isRestoring = false
    @State private var restoreFailed = false
    @State private var confirmsDiscard = false

    private var affectedCopy: String {
        let labels = failure.labels
        guard !labels.isEmpty else {
            return L10n.string("Some of your stored data couldn't be read on this device.")
        }
        if labels.count == 1 {
            return L10n.string("\(labels[0]) couldn't be read on this device.")
        }
        if labels.count == 2 {
            return L10n.string("\(labels[0]) and \(labels[1]) couldn't be read on this device.")
        }
        let listed = labels.dropLast().joined(separator: ", ")
        return L10n.string("\(listed), and \(labels.last ?? "") couldn't be read on this device.")
    }

    private var bodyMessage: String {
        if confirmsDiscard {
            return L10n.string("Saving resumes. Unreadable data stays gone.")
        }
        return affectedCopy + " " + L10n.string("Nothing was deleted. Saving paused to protect this iPhone’s copy.")
    }

    var body: some View {
        AppFitSheet(
            topPadding: SheetLayout.confirmTopCompact,
            initialHeight: 420
        ) {
            VStack(spacing: 16) {
                icon

                VStack(spacing: 8) {
                    Text(confirmsDiscard ? "Start over without this data?" : "Saving paused")
                        .font(.app(size: AppType.display, weight: .bold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .multilineTextAlignment(.center)

                    Text(bodyMessage)
                        .font(.app(size: AppType.headline, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                        .multilineTextAlignment(.center)

                    if restoreFailed, !confirmsDiscard {
                        Text("No iCloud backup available. Check iCloud Backup and sign-in.")
                            .font(.app(size: AppType.headline, weight: .medium))
                            .foregroundStyle(AppTheme.expense)
                            .multilineTextAlignment(.center)
                    }
                }
            }
        } actions: {
            if confirmsDiscard {
                AppSheetPrimaryButton("Start over", tint: AppTheme.expense) {
                    onDiscard()
                    dismiss()
                }
                AppSheetSecondaryButton("Cancel") {
                    confirmsDiscard = false
                }
            } else {
                Button {
                    Task { await restore() }
                } label: {
                    HStack(spacing: 8) {
                        if isRestoring {
                            ProgressView()
                                .tint(AppTheme.onAccent)
                        }
                        Text(isRestoring ? "Restoring…" : "Restore from iCloud")
                            .font(.app(size: AppType.title, weight: .semibold))
                    }
                    .foregroundStyle(AppTheme.onAccent)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, SheetLayout.primaryButtonVertical)
                    .background(AppTheme.accent, in: Capsule())
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(isRestoring)
                .accessibilityHint("Replaces this iPhone's data with your most recent iCloud backup")

                AppSheetSecondaryButton(
                    "Start over",
                    tint: AppTheme.expense,
                    role: nil,
                    isEnabled: !isRestoring
                ) {
                    confirmsDiscard = true
                }

                AppSheetSecondaryButton("Not now", isEnabled: !isRestoring) {
                    dismiss()
                }
            }
        }
        .animation(.easeInOut(duration: 0.2), value: confirmsDiscard)
    }

    private var icon: some View {
        ZStack {
            Circle()
                .fill((confirmsDiscard ? AppTheme.expense : AppTheme.caution).opacity(0.12))
                .frame(width: 56, height: 56)

            AppIcon(.alertTriangle)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(confirmsDiscard ? AppTheme.expense : AppTheme.caution)
        }
        .accessibilityHidden(true)
    }

    private func restore() async {
        isRestoring = true
        restoreFailed = false
        let restored = await onRestore()
        isRestoring = false
        if restored {
            dismiss()
        } else {
            restoreFailed = true
        }
    }
}

extension View {
    func storageRecoverySheet(isPresented: Binding<Bool>) -> some View {
        modifier(StorageRecoverySheetModifier(isPresented: isPresented))
    }
}

private struct StorageRecoverySheetModifier: ViewModifier {
    @Binding var isPresented: Bool
    @Environment(TransactionStore.self) private var store

    func body(content: Content) -> some View {
        content.sheet(isPresented: $isPresented) {
            if let failure = store.storageFailure {
                StorageRecoverySheet(
                    failure: failure,
                    onRestore: {
                        await CloudBackup.shared.restoreIfNeeded(into: store, force: true)
                    },
                    onDiscard: {
                        store.discardUnreadableData()
                    }
                )
                .tint(AppTheme.accent)
            }
        }
    }
}
