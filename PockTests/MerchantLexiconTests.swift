//
//  MerchantLexiconTests.swift
//  PockTests
//

import Foundation
import Testing
@testable import Pock

struct MerchantLexiconTests {
    @Test func knownMerchantsMapToCategories() {
        #expect(MerchantLexicon.category(for: "Starbucks Reserve", type: .expense) == .coffee)
        #expect(MerchantLexicon.category(for: "Grab Ride", type: .expense) == .transport)
        #expect(MerchantLexicon.category(for: "Indomaret Tebet", type: .expense) == .shopping)
        #expect(MerchantLexicon.category(for: "Token Listrik PLN", type: .expense) == .bills)
        #expect(MerchantLexicon.category(for: "Netflix", type: .expense) == .entertainment)
        #expect(MerchantLexicon.category(for: "Apotek K24", type: .expense) == .health)
        #expect(MerchantLexicon.category(for: "McDonalds", type: .expense) == .food)
    }

    @Test func longestPhraseWinsOverAShorterClash() {
        #expect(MerchantLexicon.category(for: "Air Asia boarding", type: .expense) == .transport)
    }

    @Test func incomePhrasesStayOnIncomeCategories() {
        #expect(MerchantLexicon.category(for: "Gaji September", type: .income) == .salary)
        #expect(MerchantLexicon.category(for: "Upwork freelance", type: .income) == .freelance)
        #expect(MerchantLexicon.category(for: "THR Bonus", type: .income) == .bonus)
        #expect(MerchantLexicon.category(for: "Dividen saham", type: .income) == .investment)
        #expect(MerchantLexicon.category(for: "Angpao lebaran", type: .income) == .gift)
    }

    @Test func unknownTextReturnsNil() {
        #expect(MerchantLexicon.category(for: "Budi Santoso", type: .expense) == nil)
        #expect(MerchantLexicon.category(for: "", type: .expense) == nil)
    }

    @Test func normalizeFoldsCaseAndPunctuation() {
        #expect(MerchantLexicon.normalize("STARBUCKS — Jakarta") == "starbucks jakarta")
    }
}
