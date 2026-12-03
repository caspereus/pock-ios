//
//  ReceiptFieldParserTests.swift
//  PockTests
//

import Foundation
import Testing
@testable import Pock

struct ReceiptFieldParserTests {
    private var idr: ScanContext { ScanTestSupport.context() }

    @Test func classifiesTitleAmountAndCategoryOnAReceipt() {
        let document = ScanTestSupport.layoutDocument([
            ("Starbucks Coffee", true, 0.06, 0.06),
            ("Jl. Sudirman No. 1", false, 0.14, 0.03),
            ("Caffe Latte  28.000", false, 0.40, 0.03),
            ("Butter Croissant  22.000", false, 0.46, 0.03),
            ("PPN  5.000", false, 0.62, 0.03),
            ("Grand Total  Rp 55.000", false, 0.78, 0.05),
            ("16/09/2026", false, 0.88, 0.03),
        ])

        let fields = ReceiptFieldParser.classify(document, context: idr)

        #expect(fields.title == "Starbucks Coffee")
        #expect(fields.amount == 55_000)
        #expect(fields.category == .coffee)
        #expect(fields.type == .expense)
    }

    @Test func prefersGrandTotalOverLineItemsAndTax() {
        let document = ScanTestSupport.document([
            "Indomaret Tebet",
            "Aqua  5.000",
            "Indomie  12.000",
            "PPN  1.700",
            "Grand Total  Rp 18.700",
        ])

        let amount = ReceiptFieldParser.bestAmount(in: document, context: idr)

        #expect(amount?.value == 18_700)
    }

    @Test func retailReceiptSplitsIntoLineItemDrafts() {
        let document = ScanTestSupport.layoutDocument([
            ("Starbucks Coffee", true, 0.06, 0.06),
            ("Jl. Sudirman No. 1", false, 0.14, 0.03),
            ("Caffe Latte  28.000", false, 0.40, 0.03),
            ("Butter Croissant  22.000", false, 0.46, 0.03),
            ("PPN  5.000", false, 0.62, 0.03),
            ("Grand Total  Rp 55.000", false, 0.78, 0.05),
            ("16/09/2026", false, 0.88, 0.03),
        ])

        let drafts = ReceiptFieldParser.drafts(from: document, context: idr)

        #expect(drafts.count == 2)
        #expect(drafts.map(\.amount) == [28_000, 22_000])
        #expect(drafts[0].title == "Caffe Latte")
        #expect(drafts[1].title == "Butter Croissant")
        #expect(drafts[0].category == .coffee)
        #expect(drafts.map(\.note) == ["Starbucks Coffee", "Starbucks Coffee"])
        #expect(!drafts.map(\.amount).contains(55_000))
        #expect(!drafts.map(\.amount).contains(5_000))
    }

    @Test func indomaretBasketSplitsIntoLineItemsExcludingTaxAndTotal() {
        let document = ScanTestSupport.document([
            "Indomaret Tebet",
            "Aqua  5.000",
            "Indomie  12.000",
            "PPN  1.700",
            "Grand Total  Rp 18.700",
        ])

        let drafts = ReceiptFieldParser.drafts(from: document, context: idr)

        #expect(drafts.count == 2)
        #expect(drafts.map(\.title) == ["Aqua", "Indomie"])
        #expect(drafts.map(\.amount) == [5_000, 12_000])
        #expect(drafts.allSatisfy { $0.note == "Indomaret Tebet" })
    }

    @Test func totalOnlyReceiptStaysOneDraft() {
        let document = ScanTestSupport.document([
            "Warung Bu Ani",
            "Total Rp 42.000",
        ])

        let drafts = ReceiptFieldParser.drafts(from: document, context: idr)

        #expect(drafts.count == 1)
        #expect(drafts[0].title == "Warung Bu Ani")
        #expect(drafts[0].amount == 42_000)
    }

    @Test func paymentConfirmationIsOneExpenseNamedAfterThePayee() {
        let document = ScanTestSupport.document([
            "Pembayaran Berhasil",
            "QRIS",
            "Rp 35.000",
            "Tujuan",
            "Budi Santoso",
            "16/09/2026",
            "No. Transaksi 998812345678",
        ])

        let drafts = ReceiptFieldParser.drafts(from: document, context: idr)

        #expect(drafts.count == 1)
        #expect(drafts[0].title == "Budi Santoso")
        #expect(drafts[0].amount == 35_000)
        #expect(drafts[0].type == .expense)
    }

    @Test func paymentScreenDoesNotSplitIntoStatementRows() {
        let document = ScanTestSupport.document([
            "Transfer QRIS Berhasil",
            "01/09/2026",
            "Rp 100.000",
            "Tujuan",
            "Siti Aminah",
            "02/09/2026  16:40",
        ])

        let drafts = ReceiptFieldParser.drafts(from: document, context: idr)

        #expect(drafts.count == 1)
        #expect(drafts[0].title == "Siti Aminah")
        #expect(drafts[0].amount == 100_000)
    }

    @Test func statementRowsBecomeSeparateDrafts() {
        let document = ScanTestSupport.document([
            "Mutasi Rekening",
            "01/09/2026  Starbucks Coffee  Rp 45.000",
            "02/09/2026  Grab Ride  Rp 25.000",
            "03/09/2026  Token Listrik PLN  Rp 150.000",
        ])

        let drafts = ReceiptFieldParser.drafts(from: document, context: idr)

        #expect(drafts.count == 3)
        #expect(drafts.map(\.amount) == [45_000, 25_000, 150_000])
        #expect(drafts.map(\.category) == [.coffee, .transport, .bills])
    }

    @Test func merchantMemoryOverridesAGenericGuess() {
        let memory = MerchantMemory(transactions: [
            ScanTestSupport.transaction("Warung Bu Ani", category: .food),
        ])
        let document = ScanTestSupport.document([
            "Warung Bu Ani",
            "Total Rp 42.000",
        ])

        let fields = ReceiptFieldParser.classify(
            document,
            context: ScanTestSupport.context(memory: memory)
        )

        #expect(fields.title == "Warung Bu Ani")
        #expect(fields.amount == 42_000)
        #expect(fields.category == .food)
    }

    @Test func incomeWordingMarksTheType() {
        let document = ScanTestSupport.document([
            "Gaji September",
            "Uang masuk Rp 8.000.000",
        ])

        let fields = ReceiptFieldParser.classify(document, context: idr)

        #expect(fields.type == .income)
        #expect(fields.category == .salary)
        #expect(fields.amount == 8_000_000)
    }

    @Test func ignoresYearsWhenTheyAreNotCurrencyLabeled() {
        let document = ScanTestSupport.layoutDocument([
            ("Receipt 2026", false, 0.08, 0.04),
            ("Kopi Kenangan", true, 0.16, 0.05),
            ("Total Rp 28.000", false, 0.72, 0.04),
        ])

        let amount = ReceiptFieldParser.bestAmount(in: document, context: idr)

        #expect(amount?.value == 28_000)
    }
}
