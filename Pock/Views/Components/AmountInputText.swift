//
//  AmountInputText.swift
//  Pock
//

import Foundation

/// Formats and parses amount text fields with locale-aware thousands separators.
/// IDR uses `id_ID` grouping (`.`); other currencies use `en_US` (`,`) with `.` decimals.
enum AmountInputText {
    private static let maxDigits = 12

    static func display(from value: Double, currencyCode: String) -> String {
        let amount = currencyCode == "IDR" ? value.rounded() : value
        return format(amount, currencyCode: currencyCode)
    }

    static func sanitize(_ value: String, currencyCode: String) -> String {
        if currencyCode == "IDR" {
            return sanitizeInteger(value, currencyCode: currencyCode)
        }
        return sanitizeDecimal(value, currencyCode: currencyCode)
    }

    static func parse(_ value: String, currencyCode: String) -> Double? {
        guard !value.isEmpty else { return nil }

        if currencyCode == "IDR" {
            let digits = String(value.filter(\.isNumber))
            guard !digits.isEmpty else { return nil }
            return Double(digits)
        }

        let parts = splitDecimalInput(value)
        guard !parts.integerDigits.isEmpty || !(parts.fractionDigits ?? "").isEmpty else {
            return nil
        }

        var body = parts.integerDigits.isEmpty ? "0" : parts.integerDigits
        if let fraction = parts.fractionDigits, !fraction.isEmpty {
            body += "." + fraction
        }
        return Double(body)
    }

    private static func sanitizeInteger(_ value: String, currencyCode: String) -> String {
        let digits = String(value.filter(\.isNumber).prefix(maxDigits))
        guard !digits.isEmpty else { return "" }

        let trimmed = String(digits.drop(while: { $0 == "0" }))
        let normalized = trimmed.isEmpty ? "0" : trimmed
        guard let number = Double(normalized) else { return normalized }
        return format(number, currencyCode: currencyCode)
    }

    private static func sanitizeDecimal(_ value: String, currencyCode: String) -> String {
        let parts = splitDecimalInput(value)
        let integerSource = parts.integerDigits

        if integerSource.isEmpty && parts.fractionDigits == nil && !parts.trailingDecimal {
            return ""
        }

        let cappedInteger: String
        if integerSource.isEmpty {
            cappedInteger = "0"
        } else {
            let trimmed = String(integerSource.drop(while: { $0 == "0" }))
            cappedInteger = String((trimmed.isEmpty ? "0" : trimmed).prefix(maxDigits))
        }

        guard let integerValue = Double(cappedInteger) else { return cappedInteger }
        var result = format(integerValue, currencyCode: currencyCode)

        if let fraction = parts.fractionDigits {
            result += "." + String(fraction.prefix(2))
        } else if parts.trailingDecimal {
            result += "."
        }

        return result
    }

    /// Commas are always thousands separators in this field; `.` is the decimal marker.
    /// A trailing comma (from a locale decimal pad) is treated as a trailing decimal.
    private static func splitDecimalInput(
        _ value: String
    ) -> (integerDigits: String, fractionDigits: String?, trailingDecimal: Bool) {
        let trailingDecimal = value.hasSuffix(".") || value.hasSuffix(",")
        let normalized = value.replacingOccurrences(of: ",", with: "")

        if let dot = normalized.lastIndex(of: ".") {
            let integerDigits = String(normalized[..<dot].filter(\.isNumber))
            let fractionDigits = String(normalized[normalized.index(after: dot)...].filter(\.isNumber))
            if trailingDecimal && fractionDigits.isEmpty {
                return (integerDigits, nil, true)
            }
            return (integerDigits, fractionDigits.isEmpty ? nil : fractionDigits, false)
        }

        return (String(normalized.filter(\.isNumber)), nil, trailingDecimal)
    }

    private static func format(_ value: Double, currencyCode: String) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: currencyCode == "IDR" ? "id_ID" : "en_US_POSIX")
        formatter.usesGroupingSeparator = true

        if currencyCode == "IDR" {
            formatter.maximumFractionDigits = 0
            formatter.minimumFractionDigits = 0
        } else {
            formatter.maximumFractionDigits = 2
            formatter.minimumFractionDigits = 0
        }

        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }
}
