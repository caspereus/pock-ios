import Foundation
import Testing
import UIKit
@testable import Pock

struct ImageTextExtractorTests {
    @MainActor
    @Test func recognizesRenderedReceipt() async throws {
        let image = renderedReceipt(lines: [
            ("STARBUCKS COFFEE", true),
            ("Caffe Latte     28.000", false),
            ("Croissant       22.000", false),
            ("Tax              5.000", false),
            ("Grand Total  Rp 55.000", false),
            ("Cash        Rp 100.000", false),
            ("Change       Rp 45.000", false),
            ("12/09/2026", false),
        ])
        let start = ContinuousClock.now
        let document = try await ImageTextExtractor.document(from: image, currencyCode: "IDR")
        let fields = ReceiptFieldParser.classify(document, context: ScanTestSupport.context())
        #expect(document.hasLayout)
        #expect(fields.title.lowercased().contains("starbucks"))
        #expect(fields.amount == 55_000)
        #expect(fields.category == .coffee)
        print("Scan benchmark: rendered receipt OCR and classification in \(start.duration(to: .now))")
    }

    @MainActor
    @Test func renderedReceiptPrefersStoreHeaderOverPricedItems() async throws {
        let image = renderedReceipt(lines: [
            ("INDOMARET TEBET", true),
            ("Aqua             5.000", false),
            ("Indomie         12.000", false),
            ("PPN              1.700", false),
            ("Grand Total Rp 18.700", false),
            ("16/09/2026", false),
        ])
        let document = try await ImageTextExtractor.document(from: image, currencyCode: "IDR")
        let fields = ReceiptFieldParser.classify(document, context: ScanTestSupport.context())
        #expect(fields.title.lowercased().contains("indomaret"))
        #expect(fields.amount == 18_700)
    }

    @MainActor
    @Test func renderedReceiptIgnoresKasirLabel() async throws {
        let image = renderedReceipt(lines: [
            ("TOKO SUMBER JAYA", true),
            ("Jl Melawai Raya 12", false),
            ("Nama Kasir: Ani", false),
            ("Beras 5kg       65.000", false),
            ("Total Bayar Rp 75.000", false),
            ("16/09/2026", false),
        ])
        let document = try await ImageTextExtractor.document(from: image, currencyCode: "IDR")
        let fields = ReceiptFieldParser.classify(document, context: ScanTestSupport.context())
        #expect(fields.title.lowercased().contains("sumber"))
        #expect(!fields.title.lowercased().contains("ani"))
        #expect(!fields.title.lowercased().contains("kasir"))
        #expect(fields.amount == 75_000)
    }

    @Test func cancelledExtractionDoesNotStartFallbackOCR() async {
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await ImageTextExtractor.document(from: UIImage(), currencyCode: "IDR")
        }
        await #expect(throws: CancellationError.self) { try await task.value }
    }

    @MainActor
    private func renderedReceipt(lines: [(text: String, bold: Bool)]) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let height = max(1200, 80 + lines.count * 125)
        return UIGraphicsImageRenderer(size: CGSize(width: 1000, height: height), format: format).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 1000, height: height))
            for (index, line) in lines.enumerated() {
                (line.text as NSString).draw(at: CGPoint(x: 60, y: 60 + index * 125), withAttributes: [
                    .font: UIFont.monospacedSystemFont(ofSize: 42, weight: line.bold ? .bold : .regular),
                    .foregroundColor: UIColor.black,
                ])
            }
        }
    }
}
