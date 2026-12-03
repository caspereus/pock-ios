//
//  ScanTitleGoldenTests.swift
//  PockTests
//

import Foundation
import Testing
@testable import Pock

/// Text/layout goldens for receipt title + amount. Prefer these over Vision for regression.
struct ScanTitleGoldenTests {
    @Test func titleGoldensMatchExpectedMerchantAndTotal() throws {
        let pack = try ScanTitleGoldenPack.load()
        #expect(!pack.cases.isEmpty)

        for fixture in pack.cases {
            let document = fixture.document()
            let context = ScanTestSupport.context(memory: fixture.memory())
            let fields = ReceiptFieldParser.classify(document, context: context)

            #expect(
                fields.title == fixture.expectedTitle,
                "\(fixture.id): title got \(fields.title.debugDescription), want \(fixture.expectedTitle.debugDescription)"
            )
            #expect(
                fields.amount == fixture.expectedAmount,
                "\(fixture.id): amount got \(String(describing: fields.amount)), want \(fixture.expectedAmount)"
            )

            let drafts = ReceiptFieldParser.drafts(from: document, context: context)
            if let expectedDrafts = fixture.expectedDrafts, !expectedDrafts.isEmpty {
                #expect(
                    drafts.map(\.title) == expectedDrafts.map(\.title),
                    "\(fixture.id): draft titles got \(drafts.map(\.title)), want \(expectedDrafts.map(\.title))"
                )
                #expect(
                    drafts.map(\.amount) == expectedDrafts.map(\.amount),
                    "\(fixture.id): draft amounts got \(drafts.map(\.amount)), want \(expectedDrafts.map(\.amount))"
                )
            } else {
                #expect(drafts.count == 1, "\(fixture.id): expected one total draft, got \(drafts.count)")
                #expect(drafts.first?.title == fixture.expectedTitle, "\(fixture.id): draft title mismatch")
                #expect(drafts.first?.amount == fixture.expectedAmount, "\(fixture.id): draft amount mismatch")
            }
        }
    }
}

// MARK: - Fixture models

struct ScanTitleGoldenPack: Decodable {
    var cases: [ScanTitleGoldenCase]

    static func load() throws -> ScanTitleGoldenPack {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("Fixtures/Scan/title-goldens.json")
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode(ScanTitleGoldenPack.self, from: data)
    }
}

struct ScanTitleGoldenCase: Decodable {
    var id: String
    var expectedTitle: String
    var expectedAmount: Double
    /// When set, retail baskets become one draft per item instead of a single store total.
    var expectedDrafts: [ScanTitleExpectedDraft]?
    var currencyCode: String?
    var memoryTitles: [String]?
    var lines: [String]?
    var layout: [ScanTitleLayoutLine]?

    func document() -> ScannedDocument {
        let currency = currencyCode ?? "IDR"
        if let layout {
            return ScanTestSupport.layoutDocument(
                layout.map { ($0.text, $0.isTitle, $0.y, $0.height) },
                currencyCode: currency
            )
        }
        return ScanTestSupport.document(lines ?? [], currencyCode: currency)
    }

    func memory() -> MerchantMemory {
        let titles = memoryTitles ?? []
        guard !titles.isEmpty else { return MerchantMemory() }
        return MerchantMemory(
            transactions: titles.map {
                ScanTestSupport.transaction($0, category: .other)
            }
        )
    }
}

struct ScanTitleLayoutLine: Decodable {
    var text: String
    var isTitle: Bool
    var y: Double
    var height: Double
}

struct ScanTitleExpectedDraft: Decodable {
    var title: String
    var amount: Double
}
