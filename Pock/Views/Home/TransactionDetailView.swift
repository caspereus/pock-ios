//
//  TransactionDetailView.swift
//  Pock
//

import SwiftUI

struct TransactionDetailView: View {
    @Environment(TransactionStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let transactionID: UUID

    @State private var showDeleteConfirm = false
    @State private var showEdit = false
    /// Wait for the nested confirm sheet to close before dismissing this sheet.
    @State private var dismissAfterDelete = false

    private var transaction: Transaction? {
        store.transaction(id: transactionID)
    }

    var body: some View {
        AppBottomSheet(title: "Transaction", style: .picker) {
            Group {
                if let transaction {
                    ScrollView {
                        VStack(alignment: .leading, spacing: AppLayout.section) {
                            amountHeader(transaction)
                            details(transaction)
                        }
                        .sheetContentPadding()
                        .padding(.top, SheetLayout.header)
                        .padding(.bottom, SheetLayout.bottom)
                    }
                } else {
                    FullPageEmptyState(icon: .tray, title: "Transaction not found")
                }
            }
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    Button("Edit") { showEdit = true }
                        .disabled(transaction == nil)

                    Button {
                        showDeleteConfirm = true
                    } label: {
                        AppIcon(.trash)
                    }
                    .disabled(transaction == nil)
                    .accessibilityLabel("Delete")
                }
            }
        }
        .fullScreenCover(isPresented: $showEdit) {
            if let transaction {
                AddTransactionView(existing: transaction)
            }
        }
        .deleteConfirmSheet(
            "Delete this transaction?",
            isPresented: $showDeleteConfirm,
            message: transaction.map {
                removedItemMessage(title: $0.title, amount: store.display($0.amount))
            }
        ) {
            if let transaction {
                store.delete(transaction)
                dismissAfterDelete = true
            }
        }
        .onChange(of: showDeleteConfirm) { _, isPresented in
            guard !isPresented, dismissAfterDelete else { return }
            dismissAfterDelete = false
            dismiss()
        }
    }

    private func amountHeader(_ transaction: Transaction) -> some View {
        VStack(spacing: 10) {
            TypeIcon(type: transaction.type, size: AppLayout.heroIcon)

            VStack(spacing: 6) {
                Text(signedText(for: transaction))
                    .font(.app(size: AppType.hero, weight: .bold, design: .rounded))
                    .foregroundStyle(transaction.amountTint)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)

                Text(transaction.title)
                    .font(.app(size: AppType.headline, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
    }

    private func details(_ transaction: Transaction) -> some View {
        let showsRepeats = transaction.recurringID != nil
        let showsNote = !transaction.note.isEmpty && transaction.note != transaction.title

        return AppMetricGroup {
            AppMetricRow(title: "Category", value: transaction.category.title) {
                CategoryIcon(category: transaction.category, size: 22)
            }
            AppMetricDivider()
            AppMetricRow(title: "Type", value: transaction.type.title)
            AppMetricDivider()
            AppMetricRow(
                title: "Date",
                value: transaction.date.formatted(.dateTime.weekday(.abbreviated).day().month(.wide).year())
            )

            if let recurringID = transaction.recurringID, let recurring = store.recurring(id: recurringID) {
                AppMetricDivider()
                NavigationLink {
                    RecurringDetailView(recurringID: recurringID)
                } label: {
                    AppMetricRow(title: "Repeats", value: recurring.frequency.summary, showsChevron: true)
                }
                .buttonStyle(.plain)
            } else if showsRepeats {
                AppMetricDivider()
                AppMetricRow(title: "Repeats", value: "Series removed")
            }

            if showsNote {
                AppMetricDivider()
                AppMetricRow(title: "Note", value: transaction.note)
            }
        }
    }

    private func signedText(for transaction: Transaction) -> String {
        transaction.signedAmountText(store.display(transaction.amount))
    }
}

#Preview {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            TransactionDetailView(transactionID: UUID())
        }
        .environment(TransactionStore())
        .preferredColorScheme(.light)
}
