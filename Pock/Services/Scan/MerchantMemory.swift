//
//  MerchantMemory.swift
//  Pock
//

import Foundation

/// What the user has already taught the app by categorising their own transactions.
/// This beats any general model at the merchants a person actually visits, and it
/// works the same on every device.
struct MerchantMemory {
    private var titleVotes: [String: [SpendCategory: Double]] = [:]
    private var tokenVotes: [String: [SpendCategory: Double]] = [:]
    private var canonicalTitles: [String: String] = [:]

    /// Merchant spellings handed to Vision so OCR favours names the user already has.
    private(set) var merchantNames: [String] = []

    init() {}

    init(transactions: [Transaction], limit: Int = 800) {
        let recent = transactions
            .sorted { $0.date > $1.date }
            .prefix(limit)
        guard !recent.isEmpty else { return }

        var nameCounts: [String: Int] = [:]

        for (offset, transaction) in recent.enumerated() {
            // Recent choices describe current habits better than year old ones.
            let weight = 1 + 2 * (1 - Double(offset) / Double(recent.count))
            let title = MerchantLexicon.normalize(transaction.title)
            guard !title.isEmpty else { continue }

            titleVotes[title, default: [:]][transaction.category, default: 0] += weight
            canonicalTitles[title] = transaction.title
            nameCounts[transaction.title, default: 0] += 1

            for token in tokens(in: title) {
                tokenVotes[token, default: [:]][transaction.category, default: 0] += weight
            }
        }

        merchantNames = nameCounts
            .sorted { $0.value > $1.value }
            .prefix(150)
            .map(\.key)
    }

    func category(for title: String, type: TransactionType) -> SpendCategory? {
        let normalized = MerchantLexicon.normalize(title)
        guard !normalized.isEmpty else { return nil }
        let allowed = Set(SpendCategory.defaults(for: type))

        if let votes = titleVotes[normalized],
           let winner = dominant(in: votes, allowed: allowed, minimumShare: 0.5, minimumWeight: 0.5) {
            return winner
        }

        var merged: [SpendCategory: Double] = [:]
        for token in tokens(in: normalized) {
            for (category, weight) in tokenVotes[token] ?? [:] {
                merged[category, default: 0] += weight
            }
        }
        return dominant(in: merged, allowed: allowed, minimumShare: 0.6, minimumWeight: 1.5)
    }

    /// Returns the user's own spelling when the scan clearly names a merchant they already use.
    func canonicalTitle(for title: String) -> String? {
        let normalized = MerchantLexicon.normalize(title)
        guard !normalized.isEmpty else { return nil }
        if let exact = canonicalTitles[normalized] { return exact }

        let scanned = Set(tokens(in: normalized))
        // A single token ("Cafe") must not remap a longer scanned name
        // ("Namaste Cafe Menteng") onto an unrelated past title.
        guard scanned.count >= 2 else { return nil }
        return canonicalTitles
            .filter { key, _ in
                let known = Set(tokens(in: key))
                guard known.count >= 2 else { return false }
                if known.isSubset(of: scanned) { return true }
                // Allow shortening only when most of the known name is present.
                guard scanned.isSubset(of: known) else { return false }
                return Double(scanned.count) / Double(known.count) >= 0.5
            }
            .max { $0.key.count < $1.key.count }?
            .value
    }

    func knows(_ title: String) -> Bool {
        category(for: title, type: .expense) != nil || category(for: title, type: .income) != nil
    }

    /// Compact merchant hints for the opt-in cloud scan label API.
    func scanLabelMerchants(limit: Int = 24) -> [ScanLabelAPI.Merchant] {
        merchantNames.prefix(limit).compactMap { title in
            let category = category(for: title, type: .expense)
                ?? category(for: title, type: .income)
                ?? .other
            let key = MerchantLexicon.normalize(title)
            let weight = titleVotes[key]?.values.reduce(0, +) ?? 1
            return ScanLabelAPI.Merchant(
                title: title,
                category: category.rawValue,
                weight: weight
            )
        }
    }

    private func dominant(
        in votes: [SpendCategory: Double],
        allowed: Set<SpendCategory>,
        minimumShare: Double,
        minimumWeight: Double
    ) -> SpendCategory? {
        let scoped = votes.filter { allowed.contains($0.key) && $0.key != .other }
        let total = scoped.values.reduce(0, +)
        guard total >= minimumWeight, let best = scoped.max(by: { $0.value < $1.value }) else { return nil }
        return best.value / total >= minimumShare ? best.key : nil
    }

    private func tokens(in normalized: String) -> [String] {
        normalized
            .split(separator: " ")
            .map(String.init)
            .filter { $0.count >= 4 && !MerchantMemory.stopwords.contains($0) }
    }

    private static let stopwords: Set<String> = [
        "transfer", "payment", "pembayaran", "bayar", "pesanan", "order", "qris",
        "indonesia", "jakarta", "store", "toko", "shop", "official", "tbk",
        "monthly", "bulanan", "belanja", "purchase", "invoice", "receipt", "struk",
    ]
}
