//
//  TransactionScanService.swift
//  Pock
//

import Foundation
import UIKit
import UniformTypeIdentifiers

struct TransactionScanService {
    var currencyCode: String
    var transactions: [Transaction] = []
    var cloudAssist: ScanCloudAssist = .disabled

    private var context: ScanContext {
        ScanContext(
            currencyCode: currencyCode,
            memory: MerchantMemory(transactions: transactions),
            cloudAssist: cloudAssist
        )
    }

    func drafts(
        fromImages images: [UIImage],
        onProgress: ScanProgressHandler? = nil
    ) async throws -> [ScanDraft] {
        await report(.readingPage, to: onProgress)
        let documents = try await ImageTextExtractor.documents(
            fromImages: images,
            currencyCode: currencyCode,
            customWords: context.memory.merchantNames
        )
        return try await OnDeviceTransactionParser.drafts(
            from: documents,
            context: context,
            onProgress: onProgress
        )
    }

    func drafts(
        fromPDF url: URL,
        onProgress: ScanProgressHandler? = nil
    ) async throws -> [ScanDraft] {
        await report(.readingPage, to: onProgress)
        let documents = try await ImageTextExtractor.documents(
            fromPDF: url,
            currencyCode: currencyCode,
            customWords: context.memory.merchantNames
        )
        return try await OnDeviceTransactionParser.drafts(
            from: documents,
            context: context,
            onProgress: onProgress
        )
    }

    func drafts(
        fromFile url: URL,
        onProgress: ScanProgressHandler? = nil
    ) async throws -> [ScanDraft] {
        await report(.readingFile, to: onProgress)
        let accessing = url.startAccessingSecurityScopedResource()
        defer {
            if accessing {
                url.stopAccessingSecurityScopedResource()
            }
        }

        let type = UTType(filenameExtension: url.pathExtension.lowercased())
        if type?.conforms(to: .pdf) == true {
            return try await drafts(fromPDF: url, onProgress: onProgress)
        }
        if type?.conforms(to: .image) == true {
            guard let image = UIImage(contentsOfFile: url.path) else {
                throw ScanExtractError.unreadableFile
            }
            return try await drafts(fromImages: [image], onProgress: onProgress)
        }

        let text = try string(from: url)
        if let parsed = try? TransactionCSV.decode(text), !parsed.transactions.isEmpty {
            return parsed.transactions.map(ScanDraft.init(transaction:))
        }
        return try await drafts(fromText: text, onProgress: onProgress)
    }

    func drafts(
        fromText text: String,
        onProgress: ScanProgressHandler? = nil
    ) async throws -> [ScanDraft] {
        try await OnDeviceTransactionParser.drafts(
            from: text,
            currencyCode: currencyCode,
            memory: context.memory,
            cloudAssist: cloudAssist,
            onProgress: onProgress
        )
    }

    private func string(from url: URL) throws -> String {
        if let text = try? String(contentsOf: url, encoding: .utf8) {
            return text
        }
        if let text = try? String(contentsOf: url, encoding: .isoLatin1) {
            return text
        }
        throw ScanExtractError.unreadableFile
    }

    private func report(_ stage: ScanProcessingStage, to onProgress: ScanProgressHandler?) async {
        guard let onProgress else { return }
        await MainActor.run {
            onProgress(stage)
        }
    }
}
