//
//  ScannedDocument.swift
//  Pock
//

import CoreGraphics
import Foundation

/// One recognised line placed in top-down normalized page space, where y grows downward.
struct ScannedLine: Equatable {
    var index: Int
    var text: String
    var frame: CGRect
    var isTitle: Bool
    var confidence: Double
}

/// Lines sharing a horizontal band, ordered left to right. A receipt row is a label plus a price.
struct ScannedRow: Equatable {
    var lines: [ScannedLine]

    var text: String {
        lines.map(\.text).joined(separator: "  ")
    }

    var midY: CGFloat {
        guard !lines.isEmpty else { return 0 }
        return lines.reduce(0) { $0 + $1.frame.midY } / CGFloat(lines.count)
    }

    var height: CGFloat {
        lines.map(\.frame.height).max() ?? 0
    }
}

struct ScannedMoney: Equatable {
    var value: Double
    var lineIndex: Int
    /// Text on the same line ahead of the amount, which is where receipts print the label.
    var leadingText: String
    var frame: CGRect
    var isCurrencyLabeled: Bool
    /// Also found by Apple's data detector, which rules out most OCR debris.
    var isDetectorBacked: Bool
}

struct ScannedDocument {
    var lines: [ScannedLine] = []
    var money: [ScannedMoney] = []
    var detectedDates: [Date] = []
    var transcript: String = ""
    /// False when the source was plain text, so geometry carries no meaning.
    var hasLayout: Bool = false

    var rows: [ScannedRow] {
        hasLayout ? ScannedDocument.groupIntoRows(lines) : lines.map { ScannedRow(lines: [$0]) }
    }

    var medianLineHeight: CGFloat {
        let heights = lines.map(\.frame.height).filter { $0 > 0 }.sorted()
        guard !heights.isEmpty else { return 0 }
        return heights[heights.count / 2]
    }

    func line(at index: Int) -> ScannedLine? {
        lines.first { $0.index == index }
    }

    static func groupIntoRows(_ lines: [ScannedLine]) -> [ScannedRow] {
        guard !lines.isEmpty else { return [] }
        let heights = lines.map(\.frame.height).filter { $0 > 0 }.sorted()
        let median = heights.isEmpty ? 0.02 : heights[heights.count / 2]
        let tolerance = max(median * 0.6, 0.006)

        var rows: [[ScannedLine]] = []
        for line in lines.sorted(by: { $0.frame.midY < $1.frame.midY }) {
            if var last = rows.last,
               let anchor = last.first,
               abs(line.frame.midY - anchor.frame.midY) <= tolerance {
                last.append(line)
                rows[rows.count - 1] = last
            } else {
                rows.append([line])
            }
        }
        return rows.map { ScannedRow(lines: $0.sorted { $0.frame.minX < $1.frame.minX }) }
    }
}

extension ScannedDocument {
    /// Builds a layout-free document so CSV, PDF text, and pasted text share one parsing path.
    init(plainText: String, currencyCode: String) {
        let rawLines = plainText
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        let count = max(rawLines.count, 1)
        let height = 1.0 / CGFloat(count)
        lines = rawLines.enumerated().map { index, text in
            ScannedLine(
                index: index,
                text: text,
                frame: CGRect(x: 0, y: CGFloat(index) * height, width: 1, height: height),
                isTitle: false,
                confidence: 1
            )
        }
        transcript = rawLines.joined(separator: "\n")
        hasLayout = false
        money = ScanMoneyScanner.money(in: lines, currencyCode: currencyCode, detectorValues: [])
        detectedDates = []
    }
}

/// Finds amounts inside recognised lines and records where they sit on the page.
enum ScanMoneyScanner {
    private static let pattern = """
    (?<![\\p{L}\\d])
    (?<symbol> rp\\.?|idr|usd|sgd|myr|aud|eur|gbp|jpy|krw|thb|php|vnd|inr|\\$|€|£|¥|₫|₹|₩ )?
    [\\p{Zs}]{0,3}
    (?<number>
        (?<!\\d)
        (?:
            \\d{1,3}(?:[.,\\p{Zs}]\\d{3})+(?:[.,]\\d{1,2})?
          | \\d+[.,]\\d{1,2}
          | \\d{1,12}
        )
        (?![\\p{L}\\d]|[.,]\\d)
    )
    """

    private static let regex: NSRegularExpression? = {
        try? NSRegularExpression(
            pattern: pattern,
            options: [.allowCommentsAndWhitespace, .caseInsensitive]
        )
    }()

    // Compile once; never let parts of dates, times or reference numbers become money.
    private static let nonMoneyRegex = try? NSRegularExpression(
        pattern: ScanDateParser.pattern + #"|\b\d{1,2}:\d{2}(?::\d{2})?\b"#,
        options: .caseInsensitive
    )

    private static let amountLabelRegex = try? NSRegularExpression(
        pattern: #"\b(total|amount|paid|due|jumlah|nominal|bayar)\b"#, options: .caseInsensitive
    )

    private static let identifierRegex = try? NSRegularExpression(pattern: #"\b(?:\d[ -]?){10,}\d\b"#)

    static func money(
        in lines: [ScannedLine],
        currencyCode: String,
        detectorValues: Set<Double>
    ) -> [ScannedMoney] {
        guard let regex else { return [] }
        var results: [ScannedMoney] = []

        for line in lines {
            let text = line.text
            let range = NSRange(text.startIndex..., in: text)
            let excluded = nonMoneyRegex?.matches(in: text, range: range).map(\.range) ?? []
            let identifiers = identifierRegex?.matches(in: text, range: range).map(\.range) ?? []
            for match in regex.matches(in: text, range: range) {
                let number = match.range(withName: "number")
                let labeled = match.range(withName: "symbol").location != NSNotFound
                if excluded.contains(where: { NSIntersectionRange($0, number).length > 0 }) { continue }
                if let end = Range(number, in: text)?.upperBound,
                   text[end...].trimmingCharacters(in: .whitespaces).hasPrefix("%") { continue }

                guard let numberRange = Range(match.range(withName: "number"), in: text),
                      let matchRange = Range(match.range(at: 0), in: text),
                      let value = ScanAmount.value(from: String(text[numberRange]), currencyCode: currencyCode),
                      ScanAmount.isPlausible(value, currencyCode: currencyCode)
                else { continue }

                if !labeled {
                    if identifiers.contains(where: { NSIntersectionRange($0, number).length > 0 }) { continue }
                    let raw = String(text[numberRange])
                    let isBareInteger = raw.allSatisfy(\.isNumber)
                    let prefix = String(text[..<numberRange.lowerBound])
                    let hasAmountLabel = amountLabelRegex?.firstMatch(
                        in: prefix, range: NSRange(prefix.startIndex..., in: prefix)
                    ) != nil
                    if isBareInteger && !hasAmountLabel && (ScanAmount.looksLikeYear(value) || raw.count < 3) {
                        continue
                    }
                }

                results.append(
                    ScannedMoney(
                        value: value,
                        lineIndex: line.index,
                        leadingText: String(text[text.startIndex..<matchRange.lowerBound])
                            .trimmingCharacters(in: .whitespacesAndNewlines),
                        frame: frame(of: match.range(at: 0), in: text, line: line),
                        isCurrencyLabeled: labeled,
                        isDetectorBacked: detectorValues.contains(value)
                    )
                )
            }
        }
        return results
    }

    /// Interpolates the horizontal span of a match so column position stays usable.
    private static func frame(of range: NSRange, in text: String, line: ScannedLine) -> CGRect {
        let length = max(text.utf16.count, 1)
        let start = CGFloat(range.location) / CGFloat(length)
        let end = CGFloat(range.location + range.length) / CGFloat(length)
        return CGRect(
            x: line.frame.minX + start * line.frame.width,
            y: line.frame.minY,
            width: max((end - start) * line.frame.width, 0.001),
            height: line.frame.height
        )
    }
}
