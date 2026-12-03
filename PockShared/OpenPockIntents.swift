//
//  OpenPockIntents.swift
//  Pock
//

import AppIntents
import UniformTypeIdentifiers

nonisolated struct OpenAddTransactionIntent: AppIntent {
    static var title: LocalizedStringResource = "Add Transaction"
    static var description = IntentDescription("Open Pock to log spending or income.")
    static var openAppWhenRun = true

    init() {}

    func perform() async throws -> some IntentResult {
        PockPendingOpen.queue(.add)
        return .result()
    }
}

nonisolated struct OpenScanReceiptIntent: AppIntent {
    static var title: LocalizedStringResource = "Scan Receipt"
    static var description = IntentDescription("Open Pock to scan a receipt, statement, or sheet.")
    static var openAppWhenRun = true

    init() {}

    func perform() async throws -> some IntentResult {
        PockPendingOpen.queue(.scan)
        return .result()
    }
}

/// Accepts a screenshot or photo from Shortcuts and opens Pock’s on-device OCR on it.
nonisolated struct ScanReceiptImageIntent: AppIntent {
    static var title: LocalizedStringResource = "Scan Screenshot"
    static var description = IntentDescription(
        "Read a screenshot or photo with Pock’s on-device OCR, then review the transactions."
    )
    static var openAppWhenRun = true

    @Parameter(
        title: "Image",
        description: "A screenshot or photo of a receipt, statement, or sheet.",
        supportedTypeIdentifiers: ["public.image", "public.jpeg", "public.png", "public.heic"],
        inputConnectionBehavior: .connectToPreviousIntentResult
    )
    var image: IntentFile

    static var parameterSummary: some ParameterSummary {
        Summary("Scan \(\.$image) in Pock")
    }

    init() {}

    init(image: IntentFile) {
        self.image = image
    }

    func perform() async throws -> some IntentResult {
        let data = try Self.imageData(from: image)
        try PockPendingScan.queue(data: data, typeIdentifier: image.type?.identifier)
        PockPendingOpen.queue(.scan)
        return .result()
    }

    private static func imageData(from file: IntentFile) throws -> Data {
        if !file.data.isEmpty {
            return file.data
        }
        if let url = file.fileURL {
            let data = try Data(contentsOf: url)
            guard !data.isEmpty else { throw PockPendingScanError.emptyImage }
            return data
        }
        throw PockPendingScanError.emptyImage
    }
}
