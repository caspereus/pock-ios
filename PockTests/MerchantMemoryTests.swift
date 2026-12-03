//
//  MerchantMemoryTests.swift
//  PockTests
//

import Foundation
import Testing
@testable import Pock

struct MerchantMemoryTests {
    @Test func learnsCategoryFromPastTransactions() {
        let memory = MerchantMemory(transactions: [
            ScanTestSupport.transaction("Kopi Kenangan Sudirman", category: .coffee),
            ScanTestSupport.transaction("Kopi Kenangan Sudirman", category: .coffee),
        ])

        #expect(memory.category(for: "KOPI KENANGAN SUDIRMAN", type: .expense) == .coffee)
        #expect(memory.knows("Kopi Kenangan Sudirman"))
    }

    @Test func prefersTheUsersOwnSpelling() {
        let memory = MerchantMemory(transactions: [
            ScanTestSupport.transaction("Kopi Kenangan Sudirman", category: .coffee),
        ])

        #expect(memory.canonicalTitle(for: "kopi kenangan sudirman") == "Kopi Kenangan Sudirman")
    }

    @Test func doesNotCollapseALongerScanOntoAShortPastTitle() {
        let memory = MerchantMemory(transactions: [
            ScanTestSupport.transaction("Cafe", category: .coffee),
        ])

        #expect(memory.canonicalTitle(for: "Namaste Cafe Menteng") == nil)
    }

    @Test func fuzzyMatchKeepsUsersSpellingWhenScanIsAPrefix() {
        let memory = MerchantMemory(transactions: [
            ScanTestSupport.transaction("Kopi Kenangan Sudirman", category: .coffee),
        ])

        #expect(memory.canonicalTitle(for: "Kopi Kenangan") == "Kopi Kenangan Sudirman")
    }

    @Test func recentVotesOutweighAnOlderMismatch() {
        let older = ScanTestSupport.now.addingTimeInterval(-60 * 24 * 3600)
        let memory = MerchantMemory(transactions: [
            ScanTestSupport.transaction("Warung Sate", category: .shopping, date: older),
            ScanTestSupport.transaction("Warung Sate", category: .food),
            ScanTestSupport.transaction("Warung Sate", category: .food),
        ])

        #expect(memory.category(for: "Warung Sate", type: .expense) == .food)
    }

    @Test func ignoresIncomeVotesWhenAskingAboutExpenses() {
        let memory = MerchantMemory(transactions: [
            ScanTestSupport.transaction("Upwork", category: .freelance, type: .income),
        ])

        #expect(memory.category(for: "Upwork", type: .expense) == nil)
        #expect(memory.category(for: "Upwork", type: .income) == .freelance)
    }

    @Test func exposesMerchantNamesForOCR() {
        let memory = MerchantMemory(transactions: [
            ScanTestSupport.transaction("Starbucks Coffee", category: .coffee),
            ScanTestSupport.transaction("Starbucks Coffee", category: .coffee),
            ScanTestSupport.transaction("Grab", category: .transport),
        ])

        #expect(memory.merchantNames.contains("Starbucks Coffee"))
    }
}
