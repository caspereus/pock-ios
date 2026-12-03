//
//  UserDataManagementSection.swift
//  Pock
//

import Foundation
import SwiftUI
import UniformTypeIdentifiers

struct UserDataManagementSection: View {
    @Environment(TransactionStore.self) private var store
    @Environment(AppLock.self) private var appLock
    @Environment(\.proStore) private var proStore

    @State private var showResetConfirm = false
    @State private var showImporter = false
    @State private var showImportMode = false
    @State private var showMessage = false

    @State private var pendingCSV = ""
    @State private var pendingCount = 0
    @State private var messageTitle = ""
    @State private var messageBody = ""

    private var iCloudBinding: Binding<Bool> {
        Binding(
            get: { store.iCloudBackupEnabled },
            set: { store.updateiCloudBackupEnabled($0) }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            backupSection
            transactionsSection
            resetSection
        }
        .deleteConfirmSheet(
            "Reset all data?",
            isPresented: $showResetConfirm,
            message: "Erases all Pock data and returns to setup. Can’t be undone.",
            confirmTitle: "Reset"
        ) {
            Task {
                appLock.resetForFirstLaunch()
                proStore.resetForFirstLaunch()
                await store.resetToFirstLaunch()
            }
        }
        .alert(
            "Import \(pendingCount) transactions?",
            isPresented: $showImportMode
        ) {
            Button("Merge with existing") {
                applyImport(replace: false)
            }
            Button("Replace all transactions", role: .destructive) {
                applyImport(replace: true)
            }
            Button("Cancel", role: .cancel) {
                pendingCSV = ""
            }
        } message: {
            Text("Merge keeps current data and updates matching IDs. Replace deletes existing transactions first.")
        }
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [.commaSeparatedText, .plainText],
            allowsMultipleSelection: false
        ) { result in
            handleImport(result)
        }
        .alert(messageTitle, isPresented: $showMessage) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(messageBody)
        }
    }

    private var backupSection: some View {
        SettingsGroup("Backup") {
            SettingsRow(
                title: "iCloud Backup",
                imageName: "settings-icloud",
                showsChevron: false
            ) {
                Toggle("", isOn: iCloudBinding)
                    .labelsHidden()
                    .tint(AppTheme.accent)
                    .disabled(!CloudBackup.shared.isAvailable)
            }
            .appRowSeparator(visible: true, inset: 56)

            Group {
                if let backupFile {
                    ShareLink(
                        item: backupFile,
                        preview: SharePreview("Pock backup")
                    ) {
                        SettingsRow(title: "Export Backup", imageName: "settings-export")
                    }
                    .buttonStyle(.plain)
                } else {
                    SettingsRow(title: "Export Backup", imageName: "settings-export")
                        .opacity(0.4)
                }
            }
            .appRowSeparator(visible: true, inset: 56)

            BackupRestoreButton {
                SettingsRow(title: "Restore Backup", imageName: "settings-import")
            }
            .buttonStyle(.plain)
        }
    }

    private var transactionsSection: some View {
        SettingsGroup("Transactions") {
            ShareLink(
                item: TransactionsCSVFile(
                    filename: exportFilename,
                    text: store.exportTransactionsCSV()
                ),
                preview: SharePreview("Pock transactions")
            ) {
                SettingsRow(title: "Export Transactions CSV", imageName: "settings-export")
            }
            .buttonStyle(.plain)
            .disabled(store.transactions.isEmpty)
            .opacity(store.transactions.isEmpty ? 0.4 : 1)
            .appRowSeparator(visible: true, inset: 56)

            Button {
                showImporter = true
            } label: {
                SettingsRow(title: "Import Transactions CSV", imageName: "settings-import")
            }
            .buttonStyle(.plain)
        }
    }

    private var resetSection: some View {
        SettingsGroup("Danger Zone") {
            Button {
                showResetConfirm = true
            } label: {
                SettingsRow(
                    title: "Reset all data",
                    imageName: "settings-reset",
                    destructive: true
                )
            }
            .buttonStyle(.plain)
        }
    }

    private var exportFilename: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return "Pock-transactions-\(formatter.string(from: .now)).csv"
    }

    private var backupFile: PockBackupFile? {
        guard let data = try? store.exportBackup() else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return PockBackupFile(
            filename: "Pock-backup-\(formatter.string(from: .now)).json",
            data: data
        )
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            let accessing = url.startAccessingSecurityScopedResource()
            defer {
                if accessing {
                    url.stopAccessingSecurityScopedResource()
                }
            }
            do {
                let text = try stringFromCSV(url)
                let parsed = try TransactionCSV.decode(text)
                pendingCSV = text
                pendingCount = parsed.transactions.count
                presentAfterDismissal {
                    showImportMode = true
                }
            } catch {
                presentMessage(title: "Import failed", body: error.localizedDescription)
            }
        case .failure(let error):
            presentMessage(title: "Import failed", body: error.localizedDescription)
        }
    }

    private func applyImport(replace: Bool) {
        do {
            let result = try store.importTransactionsCSV(pendingCSV, replace: replace)
            pendingCSV = ""
            var parts: [String] = []
            if replace {
                parts.append("\(result.added) imported")
            } else {
                if result.added > 0 {
                    parts.append("\(result.added) added")
                }
                if result.updated > 0 {
                    parts.append("\(result.updated) updated")
                }
            }
            if result.skipped > 0 {
                parts.append("\(result.skipped) skipped")
            }
            presentMessage(
                title: "Import complete",
                body: parts.isEmpty ? "No changes." : parts.joined(separator: ", ") + "."
            )
        } catch {
            pendingCSV = ""
            presentMessage(title: "Import failed", body: error.localizedDescription)
        }
    }

    private func presentMessage(title: String, body: String) {
        messageTitle = title
        messageBody = body
        presentAfterDismissal {
            showMessage = true
        }
    }

    private func presentAfterDismissal(_ action: @escaping () -> Void) {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(400))
            action()
        }
    }

    private func stringFromCSV(_ url: URL) throws -> String {
        if let text = try? String(contentsOf: url, encoding: .utf8) {
            return text
        }
        if let text = try? String(contentsOf: url, encoding: .isoLatin1) {
            return text
        }
        throw CSVError.unreadable
    }
}

struct BackupRestoreButton<Label: View>: View {
    @Environment(TransactionStore.self) private var store

    @State private var showBackupImporter = false
    @State private var showBackupRestoreConfirm = false
    @State private var showMessage = false
    @State private var pendingBackupData: Data?
    @State private var pendingBackup: PockBackupArchive?
    @State private var messageTitle = ""
    @State private var messageBody = ""

    @ViewBuilder var label: () -> Label

    var body: some View {
        Button {
            showBackupImporter = true
        } label: {
            label()
        }
        .fileImporter(
            isPresented: $showBackupImporter,
            allowedContentTypes: [.json],
            allowsMultipleSelection: false
        ) { result in
            handleBackupImport(result)
        }
        .deleteConfirmSheet(
            "Restore full backup?",
            isPresented: $showBackupRestoreConfirm,
            message: "Replaces your current data. PIN and Face ID stay.",
            confirmTitle: "Restore",
            confirmTint: AppTheme.accent,
            destructive: false
        ) {
            restoreBackup()
        }
        .alert(messageTitle, isPresented: $showMessage) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(messageBody)
        }
    }

    private func handleBackupImport(_ result: Result<[URL], Error>) {
        switch result {
        case let .success(urls):
            guard let url = urls.first else { return }
            let accessing = url.startAccessingSecurityScopedResource()
            defer {
                if accessing {
                    url.stopAccessingSecurityScopedResource()
                }
            }
            do {
                let data = try Data(contentsOf: url)
                let archive = try PockBackupArchive.decode(data)
                pendingBackupData = data
                pendingBackup = archive
                presentAfterDismissal {
                    showBackupRestoreConfirm = true
                }
            } catch {
                presentMessage(title: "Backup import failed", body: error.localizedDescription)
            }
        case let .failure(error):
            presentMessage(title: "Backup import failed", body: error.localizedDescription)
        }
    }

    private func restoreBackup() {
        guard let data = pendingBackupData, let backup = pendingBackup else { return }
        do {
            _ = try store.importBackup(data)
            pendingBackupData = nil
            pendingBackup = nil
            presentMessage(title: "Backup restored", body: backupRestoreSummary(backup))
        } catch {
            pendingBackupData = nil
            pendingBackup = nil
            presentMessage(title: "Backup restore failed", body: error.localizedDescription)
        }
    }

    private func backupRestoreSummary(_ backup: PockBackupArchive) -> String {
        let snapshot = backup.snapshot
        let parts = [
            String(snapshot.transactions.count) + " transactions",
            String(snapshot.accounts?.count ?? 0) + " accounts",
            String(snapshot.goals.count) + " goals",
            String(snapshot.recurrings.count) + " recurring items",
            String(snapshot.trips?.count ?? 0) + " trips",
            String(snapshot.assets.count) + " assets",
        ]
        return "Restored " + parts.joined(separator: ", ") + ", settings, and profile."
    }

    private func presentMessage(title: String, body: String) {
        messageTitle = title
        messageBody = body
        presentAfterDismissal {
            showMessage = true
        }
    }

    private func presentAfterDismissal(_ action: @escaping () -> Void) {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(400))
            action()
        }
    }
}

#Preview {
    ScrollView {
        UserDataManagementSection()
            .padding(.horizontal, AppLayout.screen)
    }
    .environment(TransactionStore())
    .environment(AppLock(startsLocked: false))
    .preferredColorScheme(.light)
}
