//
//  ScanAmount.swift
//  Pock
//

import Foundation

enum ScanAmount {
    /// Currencies printed without minor units, where "30.000" reads as thirty thousand.
    private static let zeroDecimalCodes: Set<String> = [
        "IDR", "JPY", "KRW", "VND", "CLP", "ISK", "HUF", "TWD", "COP",
        "PYG", "RWF", "UGX", "XAF", "XOF", "XPF", "KMF", "DJF", "GNF", "VUV",
    ]

    static func fractionDigits(for currencyCode: String) -> Int {
        zeroDecimalCodes.contains(currencyCode.uppercased()) ? 0 : 2
    }

    static func value(from raw: String, currencyCode: String = "") -> Double? {
        var text = raw.replacingOccurrences(of: #"[^\d.,\-]"#, with: "", options: .regularExpression)
        while let last = text.last, last == "." || last == "," {
            text.removeLast()
        }
        guard text.contains(where: \.isNumber) else { return nil }

        let isNegative = text.hasPrefix("-")
        text = text.replacingOccurrences(of: "-", with: "")

        let body: String
        if let separator = text.lastIndex(where: { $0 == "." || $0 == "," }) {
            let head = text[..<separator].filter(\.isNumber)
            let tail = text[text.index(after: separator)...].filter(\.isNumber)
            // A three digit tail is a grouping separator, one or two digits are minor units.
            if tail.count == 1 || tail.count == 2 {
                body = head + "." + tail
            } else {
                body = head + tail
            }
        } else {
            body = text
        }

        guard let value = Double(body), value.isFinite else { return nil }
        let magnitude = fractionDigits(for: currencyCode) == 0 ? value.rounded() : value
        return isNegative ? -magnitude : magnitude
    }

    /// Rejects values that are almost certainly identifiers, years, or OCR debris.
    static func isPlausible(_ value: Double, currencyCode: String) -> Bool {
        let magnitude = abs(value)
        guard magnitude > 0 else { return false }
        if fractionDigits(for: currencyCode) == 0 {
            return magnitude >= 100 && magnitude < 1_000_000_000_000
        }
        return magnitude >= 0.05 && magnitude < 100_000_000
    }

    static func looksLikeYear(_ value: Double) -> Bool {
        guard value == value.rounded() else { return false }
        return value >= 1_900 && value <= 2_100
    }
}
