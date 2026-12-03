//
//  AdjustAccountBalanceView.swift
//  Pock
//

import SwiftUI

struct AdjustAccountBalanceView: View {
    @Environment(TransactionStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let accountID: UUID

    @State private var actualDigits = AmountDigits()

    private var account: Account? { store.account(id: accountID) }

    private var currentBalance: Double { account?.balance ?? 0 }
    private var actualBalance: Double { actualDigits.value }
    private var difference: Double { actualBalance - currentBalance }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Balance adjustments update the account and Net Worth. They do not count as income or expense.")
                            .font(.app(size: AppType.footnote, weight: .medium))
                            .foregroundStyle(AppTheme.textSecondary)

                        metricRow(title: "Current Pock balance", value: store.display(currentBalance))
                        metricRow(
                            title: "Actual balance",
                            value: store.format(actualBalance),
                            emphasized: true
                        )
                        metricRow(
                            title: "Difference",
                            value: store.format(difference, signed: true),
                            tint: difference >= 0 ? AppTheme.income : AppTheme.expense
                        )
                    }
                    .padding(.top, SheetLayout.header)
                }

                AmountKeypad(
                    confirmEnabled: account != nil,
                    showsDecimal: (account?.currencyCode ?? store.currencyCode) != "IDR",
                    onDigit: { actualDigits.inputDigit($0) },
                    on000: { actualDigits.input000() },
                    onDecimal: { actualDigits.inputDecimal() },
                    onBackspace: { actualDigits.backspace() },
                    onClear: { actualDigits.clear() },
                    onConfirm: save
                )
            }
            .sheetContentPadding()
            .sheetNavigationTitle("Adjust balance")
            .sheetCloseButton { dismiss() }
            .onAppear {
                actualDigits.text = AmountDigits.text(from: currentBalance)
            }
        }
        .sheetPresentation()
    }

    private func metricRow(
        title: String,
        value: String,
        emphasized: Bool = false,
        tint: Color = AppTheme.textPrimary
    ) -> some View {
        HStack {
            Text(title)
                .font(.app(size: AppType.footnote, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)
            Spacer()
            Text(value)
                .font(.app(size: emphasized ? AppType.amount : AppType.headline, weight: .semibold, design: .rounded))
                .foregroundStyle(tint)
                .privacySensitive()
        }
        .padding(14)
        .background(AppTheme.inputSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func save() {
        guard let account else { return }
        store.adjustAccountBalance(account, to: actualBalance)
        dismiss()
    }
}
