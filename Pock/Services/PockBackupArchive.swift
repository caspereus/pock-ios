//
//  PockBackupArchive.swift
//  Pock
//

import CoreTransferable
import Foundation
import UniformTypeIdentifiers

enum PockBackupError: LocalizedError {
    case invalid
    case unsupportedVersion(Int)

    var errorDescription: String? {
        switch self {
        case .invalid:
            "This file is not a valid Pock backup."
        case let .unsupportedVersion(version):
            "This backup was created by a newer version of Pock (format \(version))."
        }
    }
}

/// A portable, full-fidelity backup. CSV remains transaction-only so it can be
/// opened and edited in spreadsheet apps.
struct PockBackupArchive: Codable {
    static let currentFormatVersion = 1

    var formatVersion: Int = currentFormatVersion
    var exportedAt: Date
    var snapshot: PockCloudSnapshot
    var language: AppLanguage
    var notifications: [AppNotification]

    init(
        exportedAt: Date = .now,
        snapshot: PockCloudSnapshot,
        language: AppLanguage,
        notifications: [AppNotification]
    ) {
        self.exportedAt = exportedAt
        self.snapshot = snapshot
        self.language = language
        self.notifications = notifications
    }

    static func decode(_ data: Data) throws -> PockBackupArchive {
        do {
            let archive = try JSONDecoder().decode(PockBackupArchive.self, from: data)
            guard archive.formatVersion <= currentFormatVersion else {
                throw PockBackupError.unsupportedVersion(archive.formatVersion)
            }
            return archive
        } catch let error as PockBackupError {
            throw error
        } catch {
            throw PockBackupError.invalid
        }
    }

    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }
}

struct PockBackupFile: Transferable {
    let filename: String
    let data: Data

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .json) { file in
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(file.filename)
            if FileManager.default.fileExists(atPath: url.path) {
                try FileManager.default.removeItem(at: url)
            }
            try file.data.write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
    }
}
