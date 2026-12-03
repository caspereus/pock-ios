//
//  ScanTestSupport.swift
//  PockTests
//

import CoreGraphics
import Foundation
@testable import Pock

enum ScanTestSupport {
    static let now: Date = {
        var components = DateComponents()
        components.year = 2026
        components.month = 9
        components.day = 16
        return Calendar(identifier: .gregorian).date(from: components) ?? Date(timeIntervalSince1970: 1_789_545_600)
    }()

    static func context(
        currencyCode: String = "IDR",
        memory: MerchantMemory = MerchantMemory(),
        now: Date = now
    ) -> ScanContext {
        ScanContext(currencyCode: currencyCode, memory: memory, now: now)
    }

    static func document(
        _ lines: [String],
        currencyCode: String = "IDR"
    ) -> ScannedDocument {
        ScannedDocument(plainText: lines.joined(separator: "\n"), currencyCode: currencyCode)
    }

    static func layoutDocument(
        _ lines: [(text: String, isTitle: Bool, y: CGFloat, height: CGFloat)],
        currencyCode: String = "IDR",
        detectorValues: Set<Double> = []
    ) -> ScannedDocument {
        let scanned = lines.enumerated().map { index, line in
            ScannedLine(
                index: index,
                text: line.text,
                frame: CGRect(x: 0.08, y: line.y, width: 0.84, height: line.height),
                isTitle: line.isTitle,
                confidence: 1
            )
        }
        return ScannedDocument(
            lines: scanned,
            money: ScanMoneyScanner.money(
                in: scanned,
                currencyCode: currencyCode,
                detectorValues: detectorValues
            ),
            detectedDates: [],
            transcript: scanned.map(\.text).joined(separator: "\n"),
            hasLayout: true
        )
    }

    static func transaction(
        _ title: String,
        category: SpendCategory,
        type: TransactionType = .expense,
        amount: Double = 25_000,
        date: Date = now
    ) -> Transaction {
        Transaction(title: title, amount: amount, type: type, category: category, date: date)
    }
}
