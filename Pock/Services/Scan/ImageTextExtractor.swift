//
//  ImageTextExtractor.swift
//  Pock
//

import CoreGraphics
import DataDetection
import PDFKit
import UIKit
import Vision

enum ScanExtractError: LocalizedError {
    case emptyImage
    case noText
    case unreadableFile

    var errorDescription: String? {
        switch self {
        case .emptyImage:
            "That image is empty."
        case .noText:
            "Couldn't read any text from that file."
        case .unreadableFile:
            "Couldn't open that file."
        }
    }
}

enum ImageTextExtractor {
    static func documents(
        fromImages images: [UIImage],
        currencyCode: String,
        customWords: [String] = []
    ) async throws -> [ScannedDocument] {
        try Task.checkCancellation()
        return try await withThrowingTaskGroup(of: ScannedDocument.self) { group in
            for image in images {
                group.addTask {
                    try await document(from: image, currencyCode: currencyCode, customWords: customWords)
                }
            }
            var pages: [ScannedDocument] = []
            for try await page in group {
                try Task.checkCancellation()
                pages.append(page)
            }
            try Task.checkCancellation()
            guard pages.contains(where: { !$0.lines.isEmpty }) else { throw ScanExtractError.noText }
            return pages
        }
    }

    static func document(
        from image: UIImage,
        currencyCode: String,
        customWords: [String] = []
    ) async throws -> ScannedDocument {
        try Task.checkCancellation()
        if #available(iOS 26.0, *) {
            do {
                return try await documentWithLayout(
                    from: image,
                    currencyCode: currencyCode,
                    customWords: customWords
                )
            } catch {
                try Task.checkCancellation()
                if error is CancellationError { throw error }
            }
        }
        return try await fallbackDocument(from: image, currencyCode: currencyCode, customWords: customWords)
    }

    /// Uses Vision's structured document recognition when it is available on newer OS versions.
    @available(iOS 26.0, *)
    private static func documentWithLayout(
        from image: UIImage,
        currencyCode: String,
        customWords: [String]
    ) async throws -> ScannedDocument {
        guard let cgImage = cgImage(from: image) else { throw ScanExtractError.emptyImage }

        var request = RecognizeDocumentsRequest()
        var options = request.textRecognitionOptions
        options.recognitionLanguages = recognitionLanguages
        options.useLanguageCorrection = true
        options.customWords = customWords
        request.textRecognitionOptions = options

        let observations = try await request.perform(
            on: cgImage,
            orientation: CGImagePropertyOrientation(image.imageOrientation)
        )
        try Task.checkCancellation()
        guard let container = observations.first?.document else { throw ScanExtractError.noText }

        let lines = container.text.lines.enumerated().compactMap { index, observation -> ScannedLine? in
            let text = observation.transcript.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { return nil }
            // Filter out low-confidence lines to reduce noise
            guard observation.confidence > 0.5 else { return nil }
            return ScannedLine(
                index: index,
                text: text,
                frame: topDownFrame(of: observation),
                isTitle: observation.isTitle,
                confidence: Double(observation.confidence)
            )
        }
        guard !lines.isEmpty else { throw ScanExtractError.noText }

        let detected = detectedData(in: container)
        return ScannedDocument(
            lines: lines,
            money: ScanMoneyScanner.money(
                in: lines,
                currencyCode: currencyCode,
                detectorValues: detected.amounts
            ),
            detectedDates: detected.dates,
            transcript: lines.map(\.text).joined(separator: "\n"),
            hasLayout: true
        )
    }

    /// Fallback when document recognition cannot place lines on the page.
    private static func fallbackDocument(
        from image: UIImage, currencyCode: String, customWords: [String]
    ) async throws -> ScannedDocument {
        guard let cgImage = cgImage(from: image) else { throw ScanExtractError.emptyImage }

        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.recognitionLanguages = recognitionLanguages
        request.customWords = customWords

        let observations = try await request.perform(
            on: cgImage,
            orientation: CGImagePropertyOrientation(image.imageOrientation)
        )
        try Task.checkCancellation()
        let lines = observations.enumerated().compactMap { index, observation -> ScannedLine? in
            guard let candidate = observation.topCandidates(1).first else { return nil }
            let text = candidate.string.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { return nil }
            // Filter out low-confidence lines to reduce noise
            guard candidate.confidence > 0.5 else { return nil }
            return ScannedLine(
                index: index, text: text, frame: topDownFrame(of: observation),
                isTitle: false, confidence: Double(candidate.confidence)
            )
        }
        guard !lines.isEmpty else { throw ScanExtractError.noText }
        return ScannedDocument(
            lines: lines,
            money: ScanMoneyScanner.money(in: lines, currencyCode: currencyCode, detectorValues: []),
            transcript: ScannedDocument.groupIntoRows(lines).map(\.text).joined(separator: "\n"),
            hasLayout: true
        )
    }

    static func documents(
        fromPDF url: URL,
        currencyCode: String,
        customWords: [String] = []
    ) async throws -> [ScannedDocument] {
        guard let pdf = PDFDocument(url: url) else { throw ScanExtractError.unreadableFile }

        var pages: [ScannedDocument] = []
        for index in 0..<pdf.pageCount {
            try Task.checkCancellation()
            guard let page = pdf.page(at: index) else { continue }
            let embedded = page.string?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            // A text layer is already perfect, so only fall back to OCR when it is missing.
            if embedded.count >= 20 {
                pages.append(ScannedDocument(plainText: embedded, currencyCode: currencyCode))
                continue
            }
            if let image = render(page),
               let scanned = try? await document(
                from: image,
                currencyCode: currencyCode,
                customWords: customWords
               ) {
                pages.append(scanned)
            }
        }

        try Task.checkCancellation()
        guard pages.contains(where: { !$0.lines.isEmpty }) else { throw ScanExtractError.noText }
        return pages
    }

    private static var recognitionLanguages: [Locale.Language] {
        var codes = ["en-US", "id-ID"]
        if let preferred = Locale.preferredLanguages.first, !codes.contains(preferred) {
            codes.insert(preferred, at: 0)
        }
        return codes.map(Locale.Language.init(identifier:))
    }

    @available(iOS 26.0, *)
    private static func detectedData(
        in container: DocumentObservation.Container
    ) -> (amounts: Set<Double>, dates: [Date]) {
        var matches = container.text.detectedData
        for table in container.tables {
            for cell in table.rows.flatMap({ $0 }) {
                matches += cell.content.text.detectedData
            }
        }

        var amounts: Set<Double> = []
        var dates: [Date] = []
        for match in matches {
            switch match.match.details {
            case .moneyAmount(let money):
                amounts.insert(NSDecimalNumber(decimal: money.amount).doubleValue)
            case .calendarEvent(let event):
                if let start = event.startDate { dates.append(start) }
            default:
                continue
            }
        }
        return (amounts, dates)
    }

    /// Vision reports normalized points from the lower left, the parser reasons top down.
    private static func topDownFrame(of observation: RecognizedTextObservation) -> CGRect {
        let xs = [observation.topLeft.x, observation.topRight.x, observation.bottomLeft.x, observation.bottomRight.x]
        let ys = [observation.topLeft.y, observation.topRight.y, observation.bottomLeft.y, observation.bottomRight.y]
        let minX = xs.min() ?? 0
        let maxX = xs.max() ?? 0
        let top = 1 - (ys.max() ?? 0)
        let bottom = 1 - (ys.min() ?? 0)
        return CGRect(x: minX, y: top, width: max(maxX - minX, 0), height: max(bottom - top, 0))
    }

    private static func render(_ page: PDFPage) -> UIImage? {
        let bounds = page.bounds(for: .mediaBox)
        guard bounds.width > 0, bounds.height > 0,
              bounds.width.isFinite, bounds.height.isFinite else { return nil }
        // Work in pixels: the default renderer scale otherwise multiplies memory by
        // the device's screen scale squared, with no additional PDF detail needed.
        let scale = min(3, 4096 / max(bounds.width, bounds.height))
        let size = CGSize(width: bounds.width * scale, height: bounds.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            context.cgContext.saveGState()
            context.cgContext.translateBy(x: 0, y: size.height)
            context.cgContext.scaleBy(x: scale, y: -scale)
            page.draw(with: .mediaBox, to: context.cgContext)
            context.cgContext.restoreGState()
        }
    }

    private static let ciContext = CIContext()

    private static func cgImage(from image: UIImage) -> CGImage? {
        if let cgImage = image.cgImage {
            return cgImage
        }
        guard let ciImage = image.ciImage else { return nil }
        return ciContext.createCGImage(ciImage, from: ciImage.extent)
    }
}

private extension CGImagePropertyOrientation {
    init(_ orientation: UIImage.Orientation) {
        switch orientation {
        case .up: self = .up
        case .down: self = .down
        case .left: self = .left
        case .right: self = .right
        case .upMirrored: self = .upMirrored
        case .downMirrored: self = .downMirrored
        case .leftMirrored: self = .leftMirrored
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}
