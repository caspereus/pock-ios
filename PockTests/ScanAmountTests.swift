//
//  ScanAmountTests.swift
//  PockTests
//

import Foundation
import Testing
@testable import Pock

struct ScanAmountTests {
    @Test func indonesianGroupingIsThousands() {
        #expect(ScanAmount.value(from: "30.000", currencyCode: "IDR") == 30_000)
        #expect(ScanAmount.value(from: "1.250.000", currencyCode: "IDR") == 1_250_000)
        #expect(ScanAmount.value(from: "35000", currencyCode: "IDR") == 35_000)
    }

    @Test func commaDecimalsStayMinorUnits() {
        #expect(ScanAmount.value(from: "12,50", currencyCode: "USD") == 12.5)
        #expect(ScanAmount.value(from: "1,250.50", currencyCode: "USD") == 1_250.5)
    }

    @Test func dollarGroupingUsesComma() {
        #expect(ScanAmount.value(from: "1,250", currencyCode: "USD") == 1_250)
    }

    @Test func idrRoundsAwayMinorUnits() {
        #expect(ScanAmount.value(from: "30.50", currencyCode: "IDR") == 31)
    }

    @Test func rejectsEmptyAndLetters() {
        #expect(ScanAmount.value(from: "Rp") == nil)
        #expect(ScanAmount.value(from: "abc") == nil)
    }

    @Test func plausibleRangeDependsOnCurrency() {
        #expect(ScanAmount.isPlausible(50, currencyCode: "IDR") == false)
        #expect(ScanAmount.isPlausible(100, currencyCode: "IDR") == true)
        #expect(ScanAmount.isPlausible(2.5, currencyCode: "USD") == true)
        #expect(ScanAmount.isPlausible(0.01, currencyCode: "USD") == false)
    }

    @Test func yearsAreDetected() {
        #expect(ScanAmount.looksLikeYear(2026))
        #expect(ScanAmount.looksLikeYear(1999))
        #expect(!ScanAmount.looksLikeYear(35_000))
        #expect(!ScanAmount.looksLikeYear(2026.5))
    }
}
