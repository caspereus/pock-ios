//
//  PockPendingScan.swift
//  Pock
//

import Foundation
import UniformTypeIdentifiers

/// Hands screenshot/photo bytes from App Intents (Shortcuts) into the in-app OCR sheet.
enum PockPendingScan {
    private static let folderName = "pending-scan"

    /// Test seam — when set, pending files live under this container instead of the App Group.
    static var containerURLOverride: URL?

    private static var directory: URL? {
        let root = containerURLOverride
            ?? FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: AppGroup.suiteName)
        return root?.appendingPathComponent(folderName, isDirectory: true)
    }

    /// Writes image payloads into the App Group, replacing any prior pending scan.
    static func queue(images: [(data: Data, typeIdentifier: String?)]) throws {
        guard !images.isEmpty else { return }
        guard let directory else {
            throw PockPendingScanError.appGroupUnavailable
        }

        clear()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        for (index, image) in images.enumerated() {
            guard !image.data.isEmpty else { continue }
            let ext = preferredExtension(for: image.typeIdentifier)
            let url = directory
                .appendingPathComponent(String(format: "%02d-%@", index, UUID().uuidString))
                .appendingPathExtension(ext)
            try image.data.write(to: url, options: .atomic)
        }

        let written = (try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil
        )) ?? []
        guard !written.isEmpty else {
            throw PockPendingScanError.emptyImage
        }
    }

    static func queue(data: Data, typeIdentifier: String? = nil) throws {
        try queue(images: [(data, typeIdentifier)])
    }

    /// Returns pending image file URLs without deleting them.
    static func pendingURLs() -> [URL] {
        guard let directory else { return [] }
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        )) ?? []
        return urls
            .filter { UTType(filenameExtension: $0.pathExtension)?.conforms(to: .image) == true }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    static func clear() {
        guard let directory else { return }
        try? FileManager.default.removeItem(at: directory)
    }

    private static func preferredExtension(for typeIdentifier: String?) -> String {
        guard let typeIdentifier,
              let type = UTType(typeIdentifier)
        else { return "jpg" }

        if type.conforms(to: .png) { return "png" }
        if type.conforms(to: .gif) { return "gif" }
        if type.conforms(to: .webP) { return "webp" }
        if type.conforms(to: .heic) || type.conforms(to: .heif) { return "heic" }
        return "jpg"
    }
}

enum PockPendingScanError: Error, LocalizedError {
    case appGroupUnavailable
    case emptyImage

    var errorDescription: String? {
        switch self {
        case .appGroupUnavailable:
            "Couldn't share the screenshot with Pock."
        case .emptyImage:
            "That image was empty."
        }
    }
}
