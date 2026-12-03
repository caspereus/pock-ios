//
//  CloudBackup.swift
//  Pock
//

import Foundation

struct PockCloudSnapshot: Codable, Equatable {
    var version: Int = 1
    var updatedAt: Date
    var transactions: [Transaction]
    var recurrings: [RecurringTransaction]
    var goals: [FinancialGoal]
    var trips: [Trip]?
    var tripModeEnabled: Bool?
    var currentTripID: UUID?
    var assets: [NetWorthAsset]
    var accounts: [Account]?
    var accountTransfers: [AccountTransfer]?
    var netWorthSnapshots: [NetWorthSnapshot]
    var budgetLimits: [SpendCategory: CategoryBudget]
    var currencyCode: String
    var appearance: AppAppearance
    var appFont: AppFontChoice?
    var hiddenExpenseCategories: Set<SpendCategory>
    var hiddenIncomeCategories: Set<SpendCategory>
    var notificationSettings: NotificationSettings
    var userName: String
    var userAge: Int?
    var hasCompletedOnboarding: Bool
}

@MainActor
final class CloudBackup {
    static let shared = CloudBackup()

    private let containerID = "iCloud.com.pock"
    private let fileName = "PockBackup.json"
    private let previousFileName = "PockBackup.previous.json"

    var isAvailable: Bool {
        FileManager.default.ubiquityIdentityToken != nil
    }

    func restoreIfNeeded(into store: TransactionStore, force: Bool = false) async -> Bool {
        guard store.iCloudBackupEnabled, isAvailable, !store.isDemoMode else { return false }
        guard let snapshot = await readSnapshot() else { return false }
        // A suspended store could not read its own data, so its `dataUpdatedAt`
        // says nothing useful. Any readable cloud snapshot beats the local one.
        guard force || store.isPersistenceSuspended || snapshot.updatedAt > store.dataUpdatedAt else {
            return false
        }
        guard store.iCloudBackupEnabled else { return false }
        store.applyCloudSnapshot(snapshot)
        return true
    }

    func push(from store: TransactionStore) async {
        guard store.iCloudBackupEnabled, isAvailable, !store.isDemoMode else { return }
        guard !store.isPersistenceSuspended else { return }
        let snapshot = store.makeCloudSnapshot()
        if let existing = await readSnapshot() {
            guard store.iCloudBackupEnabled else { return }
            if existing.updatedAt > snapshot.updatedAt { return }
            // Keep the copy this is about to overwrite whenever the push would
            // shrink a collection, so the other device's records survive a
            // last-write-wins resolution and can still be recovered.
            if snapshot.dropsRecords(comparedTo: existing) {
                await writeSnapshot(existing, fileName: previousFileName)
            }
        }
        guard store.iCloudBackupEnabled else { return }
        await writeSnapshot(snapshot)
    }

    /// The copy retained before the most recent destructive overwrite, if any.
    func previousSnapshot() async -> PockCloudSnapshot? {
        await readSnapshot(fileName: previousFileName)
    }


    /// Removes primary and previous iCloud backup files so a factory reset
    /// cannot immediately restore completed onboarding.
    func deleteBackups() async {
        await deleteBackupFile(fileName)
        await deleteBackupFile(previousFileName)
    }

    private func deleteBackupFile(_ fileName: String) async {
        guard let url = await fileURL(fileName) else { return }
        await Task.detached(priority: .utility) {
            var coordinatorError: NSError?
            NSFileCoordinator().coordinate(
                writingItemAt: url,
                options: [.forDeleting],
                error: &coordinatorError
            ) { url in
                try? FileManager.default.removeItem(at: url)
            }
        }.value
    }

    private func fileURL(_ fileName: String) async -> URL? {
        let containerID = containerID
        return await Task.detached(priority: .utility) {
            guard let root = FileManager.default.url(forUbiquityContainerIdentifier: containerID) else {
                return nil
            }
            let documents = root.appendingPathComponent("Documents", isDirectory: true)
            try? FileManager.default.createDirectory(at: documents, withIntermediateDirectories: true)
            return documents.appendingPathComponent(fileName)
        }.value
    }

    private func readSnapshot(fileName: String? = nil) async -> PockCloudSnapshot? {
        guard let url = await fileURL(fileName ?? self.fileName) else { return nil }
        return await Task.detached(priority: .utility) {
            var snapshot: PockCloudSnapshot?
            var coordinatorError: NSError?
            NSFileCoordinator().coordinate(
                readingItemAt: url,
                options: [.withoutChanges],
                error: &coordinatorError
            ) { url in
                guard FileManager.default.fileExists(atPath: url.path),
                      let data = try? Data(contentsOf: url)
                else { return }
                snapshot = try? JSONDecoder().decode(PockCloudSnapshot.self, from: data)
            }
            return snapshot
        }.value
    }

    private func writeSnapshot(_ snapshot: PockCloudSnapshot, fileName: String? = nil) async {
        guard let url = await fileURL(fileName ?? self.fileName) else { return }
        await Task.detached(priority: .utility) {
            guard let data = try? JSONEncoder().encode(snapshot) else { return }
            var coordinatorError: NSError?
            NSFileCoordinator().coordinate(
                writingItemAt: url,
                options: [.forReplacing],
                error: &coordinatorError
            ) { url in
                try? data.write(to: url, options: .atomic)
            }
        }.value
    }
}
