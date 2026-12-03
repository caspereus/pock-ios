//
//  StorageSafety.swift
//  Pock
//

import Foundation

/// Describes persisted collections that exist on disk but could not be decoded.
///
/// A failed read leaves the store holding an empty collection, and writing that
/// back would destroy the user's data permanently. While a failure is present
/// the store suspends every local write, widget refresh, and cloud push, so the
/// unreadable blob stays on disk and an iCloud restore can still recover it.
struct StorageFailure: Equatable {
    struct Item: Equatable {
        var key: String
        /// Display name for the collection, so recovery UI can name what broke.
        var label: String
        var quarantineURL: URL?
    }

    var items: [Item]
    var detectedAt: Date

    var labels: [String] { items.map(\.label) }
}

/// Copies unreadable blobs out of `UserDefaults` and onto disk, so the data can
/// be recovered or the decode bug diagnosed after the fact.
enum StorageQuarantine {
    static func clearAll() {
        guard let directory = directory() else { return }
        try? FileManager.default.removeItem(at: directory)
    }

    static func store(_ data: Data, forKey key: String, at date: Date = .now) -> URL? {
        guard let directory = directory() else { return nil }
        let url = directory.appendingPathComponent("\(key)-\(Int(date.timeIntervalSince1970)).json")
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    private static func directory() -> URL? {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
        guard let root = support.first else { return nil }
        let directory = root.appendingPathComponent("Pock/Quarantine", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            return directory
        } catch {
            return nil
        }
    }
}

extension PockCloudSnapshot {
    /// `true` when replacing `other` with this snapshot would shrink any
    /// collection — the case where last-write-wins discards real records rather
    /// than simply adding new ones.
    func dropsRecords(comparedTo other: PockCloudSnapshot) -> Bool {
        transactions.count < other.transactions.count
            || recurrings.count < other.recurrings.count
            || goals.count < other.goals.count
            || (trips?.count ?? 0) < (other.trips?.count ?? 0)
            || assets.count < other.assets.count
            || (accounts?.count ?? 0) < (other.accounts?.count ?? 0)
            || netWorthSnapshots.count < other.netWorthSnapshots.count
            || budgetLimits.count < other.budgetLimits.count
    }
}

/// Retains the outgoing state on disk before a destructive iCloud replace, so
/// last-write-wins becomes recoverable instead of final.
///
/// This is a safety net, not a merge. Two devices editing offline still resolve
/// by timestamp; the difference is that the losing side is kept and can be
/// restored rather than silently discarded.
enum SnapshotSafetyNet {
    enum Reason: String, CaseIterable {
        /// Local state about to be replaced by a newer iCloud snapshot.
        case beforeCloudRestore
        /// User records parked while demo data is on screen.
        case beforeDemoMode
    }

    static func retain(_ snapshot: PockCloudSnapshot, reason: Reason) {
        guard let url = fileURL(for: reason),
              let data = try? JSONEncoder().encode(snapshot)
        else { return }
        try? data.write(to: url, options: .atomic)
    }

    static func retained(_ reason: Reason) -> PockCloudSnapshot? {
        guard let url = fileURL(for: reason),
              let data = try? Data(contentsOf: url)
        else { return nil }
        return try? JSONDecoder().decode(PockCloudSnapshot.self, from: data)
    }

    static func discard(_ reason: Reason) {
        guard let url = fileURL(for: reason) else { return }
        try? FileManager.default.removeItem(at: url)
    }

    private static func fileURL(for reason: Reason) -> URL? {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
        guard let root = support.first else { return nil }
        let directory = root.appendingPathComponent("Pock", isDirectory: true)
        guard (try? FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )) != nil else { return nil }
        return directory.appendingPathComponent("Pock-\(reason.rawValue).json")
    }
}
