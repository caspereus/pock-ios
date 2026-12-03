//
//  TransferAccountView.swift
//  Pock
//

import SwiftUI

struct TransferAccountView: View {
    @Environment(TransactionStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var fromAccountID: UUID?

    @State private var fromID: UUID?
    @State private var toID: UUID?
    @State private var amountDigits = AmountDigits()
    @State private var showFromPicker = false
    @State private var showToPicker = false

    private var fromAccount: Account? { store.account(id: fromID) }
    private var toAccount: Account? { store.account(id: toID) }

    private var canSave: Bool {
        guard let fromAccount, let toAccount else { return false }
        return fromAccount.id != toAccount.id && amountDigits.value > 0
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Transfers do not count as income or spending.")
                            .font(.app(size: AppType.footnote, weight: .medium))
                            .foregroundStyle(AppTheme.textSecondary)

                        accountPickerRow(
                            label: "From",
                            account: fromAccount,
                            action: { showFromPicker = true }
                        )
                        accountPickerRow(
                            label: "To",
                            account: toAccount,
                            action: { showToPicker = true }
                        )

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Amount")
                                .font(.app(size: AppType.caption, weight: .medium))
                                .foregroundStyle(AppTheme.textSecondary)
                            Text(store.format(amountDigits.value))
                                .font(.app(size: 34, weight: .bold, design: .rounded))
                                .foregroundStyle(AppTheme.textPrimary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(14)
                        .background(AppTheme.inputSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                    .padding(.top, SheetLayout.header)
                }

                AmountKeypad(
                    confirmEnabled: canSave,
                    showsDecimal: store.currencyCode != "IDR",
                    onDigit: { amountDigits.inputDigit($0) },
                    on000: { amountDigits.input000() },
                    onDecimal: { amountDigits.inputDecimal() },
                    onBackspace: { amountDigits.backspace() },
                    onClear: { amountDigits.clear() },
                    onConfirm: save
                )
            }
            .sheetContentPadding()
            .sheetNavigationTitle("Transfer money")
            .sheetCloseButton { dismiss() }
            .onAppear {
                fromID = fromAccountID ?? store.mainAccount?.id ?? store.sortedAccounts.first?.id
                if toID == nil {
                    toID = store.sortedAccounts.first(where: { $0.id != fromID })?.id
                }
            }
            .sheet(isPresented: $showFromPicker) {
                AccountPickerSheet(
                    title: "From",
                    selection: $fromID,
                    excludes: Set([toID].compactMap { $0 })
                )
            }
            .sheet(isPresented: $showToPicker) {
                AccountPickerSheet(
                    title: "To",
                    selection: $toID,
                    excludes: Set([fromID].compactMap { $0 })
                )
            }
        }
        .sheetPresentation()
    }

    private func accountPickerRow(label: String, account: Account?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Text(label)
                    .font(.app(size: AppType.footnote, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
                    .frame(width: 44, alignment: .leading)

                if let account {
                    AccountIconBadge(account: account, size: 32)
                    Text(account.displayName)
                        .font(.app(size: AppType.headline, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                } else {
                    Text("Choose")
                        .font(.app(size: AppType.headline, weight: .semibold))
                        .foregroundStyle(AppTheme.accent)
                }

                Spacer()
                AppIcon(.selector)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary)
            }
            .padding(14)
            .background(AppTheme.inputSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func save() {
        guard let fromAccount, let toAccount, canSave else { return }
        store.transfer(from: fromAccount, to: toAccount, amount: amountDigits.value)
        dismiss()
    }
}
