//
//  DayTransactionsView.swift
//  Pock
//

import SwiftUI

struct DayTransactionsView: View {
    @Environment(TransactionStore.self) private var store

    let date: Date
    var tripID: UUID? = nil

    @State private var showAddTransaction = false
    @State private var editingTransaction: Transaction?
    @State private var selectedTransaction: Transaction?
    @State private var transactionPendingDelete: Transaction?
    @State private var showDeleteConfirm = false

    private var calendar: Calendar { .current }

    private var transactions: [Transaction] {
        store.transactions(on: date, tripID: tripID)
    }

    private var dayExpense: Double {
        store.totalExpense(on: date, tripID: tripID)
    }

    private var dayIncome: Double {
        store.totalIncome(on: date, tripID: tripID)
    }

    private var isToday: Bool {
        calendar.isDateInToday(date)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppLayout.section) {
                summary

                if transactions.isEmpty {
                    emptyState
                } else {
                    transactionList
                }
            }
            .padding(.horizontal, AppLayout.screen)
            .padding(.top, AppLayout.screenTop)
            .padding(.bottom, AppLayout.screenBottom)
            .appReadableWidth()
        }
        .background(AppTheme.background.ignoresSafeArea())
        .navigationTitle(isToday ? "Today" : date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)))
        .navigationBarTitleDisplayMode(.inline)
        .hidesSystemTabBar()
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showAddTransaction = true
                } label: {
                    Label { Text("Add") } icon: { AppIcon(.plus) }
                }
                .tint(AppTheme.textPrimary)
                .accessibilityLabel("Add transaction")
            }
        }
        .fullScreenCover(isPresented: $showAddTransaction) {
            AddTransactionView(initialDate: date)
        }
        .fullScreenCover(item: $editingTransaction) { transaction in
            AddTransactionView(existing: transaction)
        }
        .sheet(item: $selectedTransaction) { transaction in
            TransactionDetailView(transactionID: transaction.id)
        }
        .deleteConfirmSheet(
            "Delete this transaction?",
            isPresented: $showDeleteConfirm,
            message: transactionPendingDelete.map {
                removedItemMessage(title: $0.title, amount: store.display($0.amount))
            }
        ) {
            deletePendingTransaction()
        }
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(date.formatted(.dateTime.weekday(.wide).day().month(.wide).year()))
                .font(.app(size: AppType.subhead, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)

            Group {
                if store.showSpendingOnly {
                    summaryCard(title: "Spending", amount: store.display(dayExpense), color: AppTheme.expense)
                } else {
                    HStack(spacing: 0) {
                        summaryCard(title: "Income", amount: store.display(dayIncome), color: AppTheme.income)
                        Divider()
                            .padding(.vertical, 12)
                        summaryCard(title: "Spending", amount: store.display(dayExpense), color: AppTheme.expense)
                    }
                }
            }
            .appGrouped()
        }
    }

    private func summaryCard(title: String, amount: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.app(size: AppType.caption, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)
            Text(amount)
                .font(.app(size: AppType.amount, weight: .bold, design: .rounded))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 12)
        .padding(.horizontal, 14)
    }

    private var transactionList: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(transactions.count == 1 ? "1 transaction" : "\(transactions.count) transactions")
                .font(.app(size: AppType.title, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)

            AppGrouped {
                ForEach(transactions) { transaction in
                    SwipeToDelete {
                        requestDelete(transaction)
                    } content: {
                        Button {
                            selectedTransaction = transaction
                        } label: {
                            TransactionRow(
                                transaction: transaction,
                                formattedAmount: signedText(for: transaction),
                                showsDate: false
                            )
                        }
                        .buttonStyle(.plain)
                        .appRowSeparator(
                            visible: !transactions.isLast(transaction),
                            inset: AppLayout.listSeparatorInset
                        )
                    }
                    .contextMenu {
                        Button {
                            editingTransaction = transaction
                        } label: {
                            Label { Text("Edit") } icon: { AppIcon(.pencil) }
                        }
                        Button(role: .destructive) {
                            requestDelete(transaction)
                        } label: {
                            Label { Text("Delete") } icon: { AppIcon(.trash) }
                        }
                    }
                    .accessibilityAction(named: "Edit") {
                        editingTransaction = transaction
                    }
                    .accessibilityAction(named: "Delete") {
                        requestDelete(transaction)
                    }
                    .transition(.asymmetric(
                        insertion: .opacity,
                        removal: .opacity.combined(with: .move(edge: .trailing))
                    ))
                }
            }
            .animation(.snappy(duration: 0.28), value: transactions.map(\.id))
        }
    }

    private var emptyState: some View {
        FullPageEmptyState(
            illustration: .transactions,
            title: "No transactions this day",
            subtitle: "Log an expense or income for this date.",
            actionTitle: "Add a transaction",
            action: { showAddTransaction = true },
            fillsBackground: false,
            placement: .scroll
        )
    }

    private func signedText(for transaction: Transaction) -> String {
        transaction.signedAmountText(store.display(transaction.amount))
    }

    private func requestDelete(_ transaction: Transaction) {
        transactionPendingDelete = transaction
        showDeleteConfirm = true
    }

    private func deletePendingTransaction() {
        guard let transaction = transactionPendingDelete else { return }
        withAnimation(.snappy(duration: 0.28)) {
            store.delete(transaction)
        }
        transactionPendingDelete = nil
    }
}

#Preview {
    NavigationStack {
        DayTransactionsView(date: .now)
    }
    .environment(TransactionStore())
    .preferredColorScheme(.light)
}
