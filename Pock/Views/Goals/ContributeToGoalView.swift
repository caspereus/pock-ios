//
//  ContributeToGoalView.swift
//  Pock
//

import SwiftUI

struct ContributeToGoalView: View {
    @Environment(TransactionStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let goal: FinancialGoal
    let mode: ContributeMode

    @State private var digits = AmountDigits()
    @State private var note = ""
    @FocusState private var isNoteFocused: Bool

    private var maxAmount: Double {
        mode == .withdraw ? goal.savedAmount : .greatestFiniteMagnitude
    }

    private var currentValue: Double {
        min(digits.value, maxAmount)
    }

    private var canSave: Bool {
        currentValue > 0
    }

    var body: some View {
        NavigationStack {
                VStack(spacing: 0) {
                    AmountEntry(
                        digits: $digits,
                        amount: store.format(currentValue),
                        currencyCode: store.currencyCode,
                        caption: caption,
                        showsKeypad: !isNoteFocused
                    ) {
                        VStack(spacing: 0) {
                            Spacer(minLength: isNoteFocused ? 0 : 12)

                            noteRow
                                .appOutlined()
                        }
                    }

                    SlideToSave(
                        enabled: canSave,
                        title: mode == .add ? "Slide to add" : "Slide to withdraw",
                        tint: mode == .add ? AppTheme.income : AppTheme.expense,
                        hint: saveHint,
                        onSave: save
                    )
                    .padding(.top, 10)
                }
                .sheetContentPadding()
                .sheetNavigationTitle(mode.title)
                .toolbar {
                    ToolbarItemGroup(placement: .keyboard) {
                        Spacer()
                        Button("Done") { isNoteFocused = false }
                    }
                }
                .sheetCloseButton { dismiss() }
        }
        .sheetPresentation()
        .onChange(of: digits.text) { _, _ in
            if mode == .withdraw, digits.value > goal.savedAmount {
                digits.text = AmountDigits.text(from: goal.savedAmount)
            }
        }
    }

    private var caption: String {
        switch mode {
        case .add:
            let remaining = goal.remainingAmount
            if remaining <= 0 {
                return "This goal is already fully funded."
            }
            return "\(store.display(remaining)) left to reach \(goal.name)."
        case .withdraw:
            return "\(store.display(goal.savedAmount)) available in this goal."
        }
    }

    private var saveHint: String {
        if currentValue <= 0 {
            return mode == .add ? "Enter an amount to add" : "Enter an amount to withdraw"
        }
        return mode == .add ? "Adds to \(goal.name)" : "Withdraws from \(goal.name)"
    }

    private var noteRow: some View {
        HStack(spacing: 10) {
            AppIcon(.pencil)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)
            TextField("Notes...", text: $note)
                .font(.app(size: 15, weight: .medium))
                .foregroundStyle(AppTheme.textPrimary)
                .submitLabel(.done)
                .focused($isNoteFocused)
                .onSubmit { isNoteFocused = false }
        }
        .padding(.horizontal, 14)
        .frame(height: 44)
    }

    private func save() {
        guard canSave else { return }
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let amount = store.currencyCode == "IDR" ? currentValue.rounded() : currentValue
        switch mode {
        case .add:
            store.contribute(to: goal.id, amount: amount, note: trimmed)
        case .withdraw:
            store.withdraw(from: goal.id, amount: amount, note: trimmed)
        }
        isNoteFocused = false
        dismiss()
    }
}
