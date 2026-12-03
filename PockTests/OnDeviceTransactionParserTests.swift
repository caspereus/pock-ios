//
//  OnDeviceTransactionParserTests.swift
//  PockTests
//

import Foundation
import Testing
@testable import Pock

struct OnDeviceTransactionParserTests {
    @Test func guessCategoryUsesLexiconThenSubstrings() {
        #expect(OnDeviceTransactionParser.guessCategory(from: "Starbucks", type: .expense) == .coffee)
        #expect(OnDeviceTransactionParser.guessCategory(from: "kopikenangan", type: .expense) == .coffee)
        #expect(OnDeviceTransactionParser.guessCategory(from: "Grab Bike", type: .expense) == .transport)
        #expect(OnDeviceTransactionParser.guessCategory(from: "Unknown Shop", type: .expense) == .other)
        #expect(OnDeviceTransactionParser.guessCategory(from: "Payroll", type: .income) == .salary)
    }

    @Test func guessCategoryPrefersMerchantMemory() {
        let memory = MerchantMemory(transactions: [
            ScanTestSupport.transaction("Starbucks Coffee", category: .shopping),
        ])

        #expect(
            OnDeviceTransactionParser.guessCategory(
                from: "Starbucks Coffee",
                type: .expense,
                memory: memory
            ) == .shopping
        )
    }

    @Test func parseCategoryAcceptsRawValuesAndTitles() {
        #expect(OnDeviceTransactionParser.parseCategory("coffee", type: .expense) == .coffee)
        #expect(OnDeviceTransactionParser.parseCategory("Coffee", type: .expense) == .coffee)
        #expect(OnDeviceTransactionParser.parseCategory(nil, type: .income) == .salary)
        #expect(OnDeviceTransactionParser.parseCategory("", type: .expense) == .other)
    }

    @Test func parseTypeUnderstandsAliases() {
        #expect(OnDeviceTransactionParser.parseType("debit") == .expense)
        #expect(OnDeviceTransactionParser.parseType("credit") == .income)
        #expect(OnDeviceTransactionParser.parseType("invoice") == .expense)
        #expect(OnDeviceTransactionParser.parseType("nope") == nil)
    }

    @Test func confirmationHeuristicReadsQRISPayeeAndAmount() {
        let text = """
        Pembayaran Berhasil
        QRIS
        Rp 35.000
        Tujuan
        Budi Santoso
        16/09/2026
        """

        let draft = ReceiptHeuristicParser.confirmationDraft(from: text)

        #expect(draft?.title == "Budi Santoso")
        #expect(draft?.amount == 35_000)
        #expect(draft?.type == .expense)
    }

    @Test func emptyScanThrows() async {
        await #expect(throws: ScanExtractError.self) {
            try await OnDeviceTransactionParser.drafts(
                from: "   ",
                currencyCode: "IDR",
                memory: MerchantMemory()
            )
        }
    }

    @Test func draftsFromAClearReceiptSplitIntoLineItems() async throws {
        let text = """
        Starbucks Coffee
        Jl. Sudirman
        Caffe Latte  28.000
        Butter Croissant  22.000
        PPN  5.000
        Grand Total  Rp 55.000
        12/09/2026
        """

        let drafts = try await OnDeviceTransactionParser.drafts(
            from: text,
            currencyCode: "IDR",
            memory: MerchantMemory()
        )

        #expect(drafts.count == 2)
        #expect(drafts.map(\.title) == ["Caffe Latte", "Butter Croissant"])
        #expect(drafts.map(\.amount) == [28_000, 22_000])
        #expect(drafts[0].category == .coffee)
        #expect(drafts.allSatisfy { $0.type == .expense })
        #expect(drafts.allSatisfy { $0.note == "Starbucks Coffee" })
    }

    @Test func draftsUseLearnedMerchantSpelling() async throws {
        let memory = MerchantMemory(transactions: [
            ScanTestSupport.transaction("Kopi Kenangan Sudirman", category: .coffee),
        ])
        let text = """
        KOPI KENANGAN SUDIRMAN
        Total Rp 27.000
        """

        let drafts = try await OnDeviceTransactionParser.drafts(
            from: text,
            currencyCode: "IDR",
            memory: memory
        )

        #expect(drafts.count == 1)
        #expect(drafts[0].title == "Kopi Kenangan Sudirman")
        #expect(drafts[0].amount == 27_000)
        #expect(drafts[0].category == .coffee)
    }

    @Test func ruleValidationRejectsAnAIAmountMissingFromOCR() {
        let document = ScanTestSupport.document([
            "Starbucks Coffee",
            "Grand Total Rp 55.000",
        ])
        let rules = ReceiptFieldParser.drafts(from: document, context: ScanTestSupport.context())
        let proposal = ScanDraft(
            title: "Starbucks Coffee",
            amount: 90_000,
            type: .expense,
            category: .coffee,
            date: ScanTestSupport.now
        )

        let drafts = OnDeviceTransactionParser.ruleValidatedDrafts(
            appleIntelligence: [proposal],
            rules: rules,
            document: document
        )

        #expect(drafts == rules)
    }

    @Test func ruleValidationAnchorsFinancialFieldsWhileKeepingAGroundedAITitle() {
        let document = ScanTestSupport.document([
            "KOPI KENANGAN SUDIRMAN",
            "Grand Total Rp 27.000",
            "12/09/2026",
        ])
        let rules = ReceiptFieldParser.drafts(from: document, context: ScanTestSupport.context())
        let proposal = ScanDraft(
            title: "Kopi Kenangan Sudirman",
            amount: 27_000,
            type: .income,
            category: .coffee,
            date: Date(timeIntervalSince1970: 0),
            note: "Iced coffee"
        )

        let drafts = OnDeviceTransactionParser.ruleValidatedDrafts(
            appleIntelligence: [proposal],
            rules: rules,
            document: document
        )

        #expect(drafts.count == 1)
        #expect(drafts[0].title == "Kopi Kenangan Sudirman")
        #expect(drafts[0].amount == rules[0].amount)
        #expect(drafts[0].type == rules[0].type)
        #expect(drafts[0].date == rules[0].date)
        #expect(drafts[0].note == "Iced coffee")
    }

    @Test func ruleValidationKeepsStatementRowsInsteadOfModelGrouping() {
        let document = ScanTestSupport.document([
            "Mutasi Rekening",
            "12/09/2026  GoPay QRIS Rp 35.000",
            "13/09/2026  Starbucks Rp 45.000",
        ])
        let rules = ReceiptFieldParser.drafts(from: document, context: ScanTestSupport.context())
        let proposal = ScanDraft(
            title: "Combined payment",
            amount: 35_000,
            type: .expense,
            category: .other,
            date: ScanTestSupport.now
        )

        let drafts = OnDeviceTransactionParser.ruleValidatedDrafts(
            appleIntelligence: [proposal],
            rules: rules,
            document: document
        )

        #expect(drafts == rules)
        #expect(drafts.map(\.amount) == [35_000, 45_000])
    }

    @Test func AIRunsForSingleDraftsButNotMultiRowLayouts() {
        let clear = ScanTestSupport.document([
            "Starbucks Coffee",
            "Grand Total Rp 55.000",
        ])
        let ambiguous = ScanTestSupport.document([
            "Merchant 482",
            "Total Rp 55.000",
        ])
        let confirmation = ScanTestSupport.document([
            "Pembayaran Berhasil",
            "Rp 35.000",
            "Tujuan: Budi Santoso",
        ])
        let statement = ScanTestSupport.document([
            "Mutasi Rekening",
            "12/09/2026  GoPay QRIS Rp 35.000",
            "13/09/2026  Starbucks Rp 45.000",
        ])
        let context = ScanTestSupport.context()

        #expect(OnDeviceTransactionParser.shouldUseAppleIntelligence(
            rules: ReceiptFieldParser.drafts(from: clear, context: context), document: clear
        ))
        #expect(OnDeviceTransactionParser.shouldUseAppleIntelligence(
            rules: ReceiptFieldParser.drafts(from: ambiguous, context: context), document: ambiguous
        ))
        #expect(OnDeviceTransactionParser.shouldUseAppleIntelligence(
            rules: ReceiptFieldParser.drafts(from: confirmation, context: context), document: confirmation
        ))
        #expect(!OnDeviceTransactionParser.shouldUseAppleIntelligence(
            rules: ReceiptFieldParser.drafts(from: statement, context: context), document: statement
        ))

        let basket = ScanTestSupport.document([
            "Starbucks Coffee",
            "Caffe Latte  28.000",
            "Butter Croissant  22.000",
            "PPN  5.000",
            "Grand Total  Rp 55.000",
        ])
        #expect(!OnDeviceTransactionParser.shouldUseAppleIntelligence(
            rules: ReceiptFieldParser.drafts(from: basket, context: context), document: basket
        ))
    }

    @Test func dateParserReadsIndonesianAndISODates() {
        let limit = ScanTestSupport.now
        let dates = ScanDateParser.dates(
            in: "Paid 12/09/2026 and again 2026-08-01",
            notAfter: limit
        )

        #expect(dates.count == 2)
        #expect(ScanDateParser.date(from: "12/09/2026") != nil)
        #expect(ScanDateParser.date(from: "2026-08-01") != nil)
    }
}
