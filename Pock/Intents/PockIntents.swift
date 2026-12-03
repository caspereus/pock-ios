//
//  PockIntents.swift
//  Pock
//

import AppIntents
import Foundation

enum PockIntentError: Error, CustomLocalizedStringResourceConvertible {
    case invalidAmount
    case needsOnboarding

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .invalidAmount:
            "Enter an amount greater than zero."
        case .needsOnboarding:
            "Open Pock to finish setup first."
        }
    }
}

nonisolated enum IntentCategory: String, AppEnum, CaseIterable, Sendable {
    case food
    case coffee
    case transport
    case shopping
    case bills
    case entertainment
    case health
    case salary
    case freelance
    case bonus
    case investment
    case gift
    case other

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Category"

    static var caseDisplayRepresentations: [IntentCategory: DisplayRepresentation] = [
        .food: "Food",
        .coffee: "Coffee",
        .transport: "Transport",
        .shopping: "Shopping",
        .bills: "Bills",
        .entertainment: "Entertainment",
        .health: "Health",
        .salary: "Salary",
        .freelance: "Freelance",
        .bonus: "Bonus",
        .investment: "Investment",
        .gift: "Gift",
        .other: "Other",
    ]
}

nonisolated struct LogExpenseIntent: AppIntent {
    static var title: LocalizedStringResource = "Log Expense"
    static var description = IntentDescription("Save spending in Pock without opening the app.")
    static var openAppWhenRun = false
    static var authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

    @Parameter(title: "Amount", description: "Amount in your Pock currency.")
    var amount: Double

    @Parameter(title: "Category")
    var category: IntentCategory

    @Parameter(title: "Note")
    var note: String?

    static var parameterSummary: some ParameterSummary {
        Summary("Log \(\.$amount) for \(\.$category)") {
            \.$note
        }
    }

    init() {}

    init(amount: Double, category: IntentCategory, note: String? = nil) {
        self.amount = amount
        self.category = category
        self.note = note
    }

    func perform() async throws -> some IntentResult & ReturnsValue<Double> & ProvidesDialog {
        let saved = try await PockIntentActions.log(
            amount: amount,
            type: .expense,
            selected: category,
            note: note
        ) {
            try await $category.requestDisambiguation(
                among: $0,
                dialog: "Pick an expense category."
            )
        }
        return .result(value: saved.amount, dialog: IntentDialog(stringLiteral: saved.dialog))
    }
}

nonisolated struct LogIncomeIntent: AppIntent {
    static var title: LocalizedStringResource = "Log Income"
    static var description = IntentDescription("Save income in Pock without opening the app.")
    static var openAppWhenRun = false
    static var authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

    @Parameter(title: "Amount", description: "Amount in your Pock currency.")
    var amount: Double

    @Parameter(title: "Category")
    var category: IntentCategory

    @Parameter(title: "Note")
    var note: String?

    static var parameterSummary: some ParameterSummary {
        Summary("Log \(\.$amount) for \(\.$category)") {
            \.$note
        }
    }

    init() {}

    init(amount: Double, category: IntentCategory, note: String? = nil) {
        self.amount = amount
        self.category = category
        self.note = note
    }

    func perform() async throws -> some IntentResult & ReturnsValue<Double> & ProvidesDialog {
        let saved = try await PockIntentActions.log(
            amount: amount,
            type: .income,
            selected: category,
            note: note
        ) {
            try await $category.requestDisambiguation(
                among: $0,
                dialog: "Pick an income category."
            )
        }
        return .result(value: saved.amount, dialog: IntentDialog(stringLiteral: saved.dialog))
    }
}

nonisolated struct GetBalanceIntent: AppIntent {
    static var title: LocalizedStringResource = "Get Balance"
    static var description = IntentDescription("Hear your Pock balance and this month’s spending.")
    static var openAppWhenRun = false
    static var authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    func perform() async throws -> some IntentResult & ReturnsValue<Double> & ProvidesDialog {
        let summary = try await PockIntentActions.balanceSummary()
        return .result(value: summary.balance, dialog: IntentDialog(stringLiteral: summary.dialog))
    }
}

enum PockSiri {
    @MainActor
    static func donate(amount: Double, type: TransactionType, category: SpendCategory, note: String) {
        let intentCategory = IntentCategory(rawValue: category.rawValue) ?? .other
        let donatedNote = note.isEmpty ? nil : note
        Task {
            switch type {
            case .expense:
                try? await LogExpenseIntent(amount: amount, category: intentCategory, note: donatedNote).donate()
            case .income:
                try? await LogIncomeIntent(amount: amount, category: intentCategory, note: donatedNote).donate()
            }
        }
    }
}

private enum PockIntentActions {
    struct SavedTransaction: Sendable {
        var amount: Double
        var dialog: String
    }

    struct BalanceSummary: Sendable {
        var balance: Double
        var dialog: String
    }

    @MainActor
    static func log(
        amount: Double,
        type: TransactionType,
        selected: IntentCategory,
        note: String?,
        disambiguate: ([IntentCategory]) async throws -> IntentCategory
    ) async throws -> SavedTransaction {
        let store = TransactionStore.shared
        guard store.hasCompletedOnboarding else { throw PockIntentError.needsOnboarding }

        let resolvedAmount = normalizedAmount(amount, currencyCode: store.currencyCode)
        guard resolvedAmount > 0 else { throw PockIntentError.invalidAmount }

        var resolvedIntent = selected
        let allowed = store.pickerCategories(for: type).compactMap { IntentCategory(rawValue: $0.rawValue) }
        if !allowed.contains(resolvedIntent) {
            resolvedIntent = try await disambiguate(allowed)
        }

        let resolvedCategory = SpendCategory(rawValue: resolvedIntent.rawValue) ?? .other
        let trimmed = note?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let title = trimmed.isEmpty ? resolvedCategory.title : trimmed
        store.add(
            Transaction(
                title: title,
                amount: resolvedAmount,
                type: type,
                category: resolvedCategory,
                note: trimmed
            )
        )

        let amountText = store.format(resolvedAmount)
        let verb = type == .income ? "Logged" : "Saved"
        return SavedTransaction(
            amount: resolvedAmount,
            dialog: "\(verb) \(amountText) for \(resolvedCategory.title)."
        )
    }

    @MainActor
    static func balanceSummary() throws -> BalanceSummary {
        let store = TransactionStore.shared
        guard store.hasCompletedOnboarding else { throw PockIntentError.needsOnboarding }

        let interval = Calendar.current.dateInterval(of: .month, for: .now)
            ?? DateInterval(start: Calendar.current.startOfDay(for: .now), duration: 86_400)
        let balance = store.balance
        let spent = store.totalExpense(in: interval)
        let income = store.totalIncome(in: interval)

        var parts = ["Your balance is \(store.format(balance, signed: true))."]
        if income > 0 || spent > 0 {
            parts.append("This month you earned \(store.format(income)) and spent \(store.format(spent)).")
        }
        return BalanceSummary(balance: balance, dialog: parts.joined(separator: " "))
    }

    private static func normalizedAmount(_ amount: Double, currencyCode: String) -> Double {
        if currencyCode == "IDR" {
            return amount.rounded()
        }
        return (amount * 100).rounded() / 100
    }
}

nonisolated struct PockShortcuts: AppShortcutsProvider {
    static var shortcutTileColor: ShortcutTileColor { .blue }

    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: LogExpenseIntent(),
            phrases: [
                "Log an expense in \(.applicationName)",
                "Add an expense in \(.applicationName)",
                "Log \(\.$category) in \(.applicationName)",
            ],
            shortTitle: "Log expense",
            systemImageName: "arrow.up.circle"
        )
        AppShortcut(
            intent: GetBalanceIntent(),
            phrases: [
                "What's my balance in \(.applicationName)",
                "Check my balance in \(.applicationName)",
            ],
            shortTitle: "Get balance",
            systemImageName: "banknote"
        )
        AppShortcut(
            intent: OpenScanReceiptIntent(),
            phrases: [
                "Scan a receipt in \(.applicationName)",
                "Scan in \(.applicationName)",
            ],
            shortTitle: "Scan receipt",
            systemImageName: "doc.viewfinder"
        )
    }
}
