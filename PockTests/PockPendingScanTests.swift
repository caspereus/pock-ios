//
//  PockPendingScanTests.swift
//  PockTests
//

import Foundation
import Testing
import UniformTypeIdentifiers
@testable import Pock

struct PockPendingScanTests {
    @Test func queuesAndClearsPendingImages() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("pock-pending-scan-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer {
            PockPendingScan.containerURLOverride = nil
            try? FileManager.default.removeItem(at: root)
        }

        PockPendingScan.containerURLOverride = root
        PockPendingScan.clear()
        #expect(PockPendingScan.pendingURLs().isEmpty)

        let pngHeader = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
        try PockPendingScan.queue(data: pngHeader, typeIdentifier: UTType.png.identifier)

        let urls = PockPendingScan.pendingURLs()
        #expect(urls.count == 1)
        #expect(urls[0].pathExtension == "png")
        #expect(try Data(contentsOf: urls[0]) == pngHeader)

        PockPendingScan.clear()
        #expect(PockPendingScan.pendingURLs().isEmpty)
    }

    @Test func rejectsEmptyImageData() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("pock-pending-scan-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer {
            PockPendingScan.containerURLOverride = nil
            try? FileManager.default.removeItem(at: root)
        }

        PockPendingScan.containerURLOverride = root
        #expect(throws: PockPendingScanError.emptyImage) {
            try PockPendingScan.queue(data: Data())
        }
    }

    @Test func replacingQueueClearsPreviousImages() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("pock-pending-scan-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer {
            PockPendingScan.containerURLOverride = nil
            try? FileManager.default.removeItem(at: root)
        }

        PockPendingScan.containerURLOverride = root
        try PockPendingScan.queue(data: Data([1, 2, 3]), typeIdentifier: UTType.jpeg.identifier)
        try PockPendingScan.queue(data: Data([4, 5, 6]), typeIdentifier: UTType.jpeg.identifier)

        let urls = PockPendingScan.pendingURLs()
        #expect(urls.count == 1)
        #expect(try Data(contentsOf: urls[0]) == Data([4, 5, 6]))
    }
}
