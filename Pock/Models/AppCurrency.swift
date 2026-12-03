//
//  AppCurrency.swift
//  Pock
//

import Foundation

struct AppCurrency: Identifiable, Hashable {
    let code: String
    let name: String
    let symbol: String

    var id: String { code }

    /// Best-effort flag for the currency’s primary region.
    var flagEmoji: String {
        let region = Self.flagRegion[code] ?? String(code.prefix(2)).uppercased()
        guard region.count == 2 else { return "🏳️" }
        if region == "EU" { return "🇪🇺" }
        return Self.flagEmoji(forRegionCode: region)
    }

    private static let suggestedCodes = [
        "IDR", "USD", "EUR", "GBP", "JPY", "SGD",
        "MYR", "AUD", "THB", "CNY", "HKD", "PHP"
    ]

    private static let excludedCodes: Set<String> = [
        "XXX", "XTS", "XAU", "XAG", "XPT", "XPD",
        "XBA", "XBB", "XBC", "XBD", "XDR"
    ]

    /// ISO currency → ISO region used for the flag glyph.
    private static let flagRegion: [String: String] = [
        "IDR": "ID", "USD": "US", "EUR": "EU", "GBP": "GB", "JPY": "JP",
        "SGD": "SG", "MYR": "MY", "AUD": "AU", "THB": "TH", "CNY": "CN",
        "HKD": "HK", "PHP": "PH", "KRW": "KR", "INR": "IN", "CAD": "CA",
        "CHF": "CH", "NZD": "NZ", "VND": "VN", "TWD": "TW", "AED": "AE",
        "SAR": "SA", "BRL": "BR", "MXN": "MX", "ZAR": "ZA", "SEK": "SE",
        "NOK": "NO", "DKK": "DK", "PLN": "PL", "TRY": "TR", "RUB": "RU"
    ]

    private static var catalogCache: (locale: String, items: [AppCurrency], byCode: [String: AppCurrency])?

    static var catalog: [AppCurrency] { localizedCatalog.items }

    private static var byCode: [String: AppCurrency] { localizedCatalog.byCode }

    static var suggested: [AppCurrency] {
        suggestedCodes.compactMap { byCode[$0] }
    }

    /// Currency for the device region, falling back to IDR.
    static var regionDefault: AppCurrency {
        if let code = Locale.current.currency?.identifier {
            return named(code)
        }
        return named("IDR")
    }

    private static var localizedCatalog: (locale: String, items: [AppCurrency], byCode: [String: AppCurrency]) {
        let locale = AppLanguage.resolvedLocale.identifier
        if let catalogCache, catalogCache.locale == locale {
            return catalogCache
        }
        let items = Locale.Currency.isoCurrencies
            .map(\.identifier)
            .filter { excludedCodes.contains($0) == false }
            .map(make)
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        let byCode = Dictionary(uniqueKeysWithValues: items.map { ($0.code, $0) })
        let value = (locale, items, byCode)
        catalogCache = value
        return value
    }

    static func named(_ code: String) -> AppCurrency {
        byCode[code] ?? make(code)
    }

    static func search(_ query: String) -> [AppCurrency] {
        let needle = query.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: AppLanguage.resolvedLocale)
        return catalog.filter { currency in
            currency.code.localizedCaseInsensitiveContains(query)
                || currency.symbol.localizedCaseInsensitiveContains(query)
                || currency.name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: AppLanguage.resolvedLocale)
                    .contains(needle)
        }
    }

    private static func make(_ code: String) -> AppCurrency {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = code
        if code == "IDR" {
            formatter.locale = Locale(identifier: "id_ID")
        }

        return AppCurrency(
            code: code,
            name: AppLanguage.resolvedLocale.localizedString(forCurrencyCode: code) ?? code,
            symbol: formatter.currencySymbol ?? code
        )
    }

    private static func flagEmoji(forRegionCode code: String) -> String {
        let upper = code.uppercased()
        guard upper.count == 2,
              upper.unicodeScalars.allSatisfy({ CharacterSet.uppercaseLetters.contains($0) })
        else { return "🏳️" }
        let base: UInt32 = 127397
        let scalars = upper.unicodeScalars.compactMap { UnicodeScalar(base + $0.value) }
        return String(String.UnicodeScalarView(scalars))
    }
}
