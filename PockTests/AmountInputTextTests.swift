//
//  AmountInputTextTests.swift
//  PockTests
//

import Foundation
import Testing
@testable import Pock

struct AmountInputTextTests {
    @Test func idrAddsGroupingSeparatorsWhileTyping() {
        #expect(AmountInputText.sanitize("2000000", currencyCode: "IDR") == "2.000.000")
        #expect(AmountInputText.sanitize("500000", currencyCode: "IDR") == "500.000")
        #expect(AmountInputText.sanitize("1000", currencyCode: "IDR") == "1.000")
    }

    @Test func idrDisplayFormatsExistingLimits() {
        #expect(AmountInputText.display(from: 2_000_000, currencyCode: "IDR") == "2.000.000")
        #expect(AmountInputText.display(from: 500_000, currencyCode: "IDR") == "500.000")
    }

    @Test func idrParseStripsGrouping() {
        #expect(AmountInputText.parse("2.000.000", currencyCode: "IDR") == 2_000_000)
        #expect(AmountInputText.parse("500.000", currencyCode: "IDR") == 500_000)
        #expect(AmountInputText.parse("2000000", currencyCode: "IDR") == 2_000_000)
    }

    @Test func idrSanitizeIsStableAcrossEdits() {
        let formatted = AmountInputText.sanitize("2000000", currencyCode: "IDR")
        #expect(formatted == "2.000.000")
        #expect(AmountInputText.sanitize(formatted, currencyCode: "IDR") == "2.000.000")
        #expect(AmountInputText.sanitize("2.000.00", currencyCode: "IDR") == "200.000")
    }

    @Test func usdAddsGroupingSeparators() {
        #expect(AmountInputText.sanitize("1000", currencyCode: "USD") == "1,000")
        #expect(AmountInputText.sanitize("1000.5", currencyCode: "USD") == "1,000.5")
        #expect(AmountInputText.sanitize("1,000.50", currencyCode: "USD") == "1,000.50")
    }

    @Test func usdKeepsTrailingDecimalWhileTyping() {
        #expect(AmountInputText.sanitize("1000.", currencyCode: "USD") == "1,000.")
        #expect(AmountInputText.sanitize("1,000.", currencyCode: "USD") == "1,000.")
    }

    @Test func usdParseHandlesGroupedValues() {
        #expect(AmountInputText.parse("1,000", currencyCode: "USD") == 1_000)
        #expect(AmountInputText.parse("1,000.5", currencyCode: "USD") == 1_000.5)
        #expect(AmountInputText.parse("1,00", currencyCode: "USD") == 100)
    }

    @Test func usdDeletionFromGroupedValueKeepsDigits() {
        #expect(AmountInputText.sanitize("1,00", currencyCode: "USD") == "100")
        #expect(AmountInputText.sanitize("1,0", currencyCode: "USD") == "10")
    }

    @Test func emptyInputStaysEmpty() {
        #expect(AmountInputText.sanitize("", currencyCode: "IDR") == "")
        #expect(AmountInputText.parse("", currencyCode: "IDR") == nil)
        #expect(AmountInputText.sanitize("", currencyCode: "USD") == "")
    }
}
