//
//  GroupedTransactionList.swift
//  Pock
//

import SwiftUI

struct GroupedTransactionList: View {
    @Environment(TransactionStore.self) private var store

    let transactions: [Transaction]
    var onDelete: ((Transaction) -> Void)? = nil
    /// When the page already scopes to a category/account, avoid restating it on every row.
    var subtitleStyle: TransactionRowSubtitle = .categoryAndAccount
    var showsCategoryIcon: Bool = true
    /// Hide day net when it would duplicate the only row amount.
    var showsDayNetWhenSingle: Bool = true

    @State private var editing: Transaction?
    @State private var selectedTransaction: Transaction?

    private var groups: [TransactionDayGroup] {
        transactions.groupedByDay()
    }

    var body: some View {
        LazyVStack(alignment: .leading, spacing: AppLayout.section) {
            ForEach(groups) { group in
                VStack(alignment: .leading, spacing: 7) {
                    dayHeader(group)

                    AppGrouped {
                        ForEach(group.transactions) { transaction in
                            row(transaction, showSeparator: !group.transactions.isLast(transaction))
                        }
                    }
                }
            }
        }
        .animation(.snappy(duration: 0.28), value: transactions.map(\.id))
        .fullScreenCover(item: $editing) { transaction in
            AddTransactionView(existing: transaction)
        }
        .sheet(item: $selectedTransaction) { transaction in
            TransactionDetailView(transactionID: transaction.id)
        }
    }

    private func dayHeader(_ group: TransactionDayGroup) -> some View {
        let title = group.title()
        let count = group.transactions.count
        let countText = count == 1 ? "1 transaction" : "\(count) transactions"
        let showNet = count > 1 || showsDayNetWhenSingle
        let netText = store.display(group.netAmount, signed: true)

        return HStack {
            Text(title)
                .font(.app(size: AppType.headline, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)
            Spacer(minLength: 8)
            if showNet {
                Text(netText)
                    .font(.app(size: AppType.headline, weight: .semibold, design: .rounded))
                    .foregroundStyle(group.netAmount > 0 ? AppTheme.income : AppTheme.textPrimary)
                    .contentTransition(.numericText())
            }
        }
        .padding(.horizontal, 4)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityLabel(
            showNet
                ? "\(title), \(countText), \(store.format(group.netAmount, signed: true))"
                : "\(title), \(countText)"
        )
    }

    @ViewBuilder
    private func row(_ transaction: Transaction, showSeparator: Bool) -> some View {
        if let onDelete {
            SwipeToDelete {
                onDelete(transaction)
            } content: {
                transactionLink(transaction)
                    .appRowSeparator(visible: showSeparator, inset: AppLayout.listSeparatorInset)
            }
            .contextMenu {
                Button {
                    editing = transaction
                } label: {
                    Label { Text("Edit") } icon: { AppIcon(.pencil) }
                }
                Button(role: .destructive) {
                    onDelete(transaction)
                } label: {
                    Label { Text("Delete") } icon: { AppIcon(.trash) }
                }
            }
            .accessibilityAction(named: "Edit") {
                editing = transaction
            }
            .accessibilityAction(named: "Delete") {
                onDelete(transaction)
            }
            .transition(.asymmetric(
                insertion: .opacity,
                removal: .opacity.combined(with: .move(edge: .trailing))
            ))
        } else {
            transactionLink(transaction)
                .appRowSeparator(visible: showSeparator, inset: AppLayout.listSeparatorInset)
                .contextMenu {
                    Button {
                        editing = transaction
                    } label: {
                        Label { Text("Edit") } icon: { AppIcon(.pencil) }
                    }
                }
        }
    }

    private func transactionLink(_ transaction: Transaction) -> some View {
        Button {
            selectedTransaction = transaction
        } label: {
            TransactionRow(
                transaction: transaction,
                formattedAmount: signedText(for: transaction),
                showsDate: false,
                showsCategoryIcon: showsCategoryIcon,
                subtitleStyle: subtitleStyle
            )
        }
        .buttonStyle(.plain)
    }

    private func signedText(for transaction: Transaction) -> String {
        transaction.signedAmountText(store.display(transaction.amount))
    }
}
