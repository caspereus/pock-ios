//
//  SearchTransactionsView.swift
//  Pock
//

import SwiftUI

struct SearchTransactionsView: View {
    @Environment(TransactionStore.self) private var injectedStore: TransactionStore?

    private var store: TransactionStore { injectedStore ?? .shared }

    @State private var query = ""
    @State private var transactionPendingDelete: Transaction?
    @State private var showDeleteConfirm = false
    @FocusState private var isSearchFocused: Bool

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var results: [Transaction] {
        store.transactions(matching: trimmedQuery)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppLayout.section) {
                searchField

                if store.transactions.isEmpty {
                    FullPageEmptyState(
                        illustration: .transactions,
                        title: "No transactions yet",
                        subtitle: "Log an expense or income first.",
                        fillsBackground: false,
                        placement: .scroll
                    )
                } else if trimmedQuery.isEmpty {
                    FullPageEmptyState(
                        icon: .search,
                        illustration: .search,
                        title: "Search transactions",
                        subtitle: "Find by title, note, category, or amount.",
                        fillsBackground: false,
                        placement: .scroll
                    )
                } else if results.isEmpty {
                    FullPageEmptyState(
                        icon: .search,
                        illustration: .search,
                        title: "No matches",
                        subtitle: "Nothing matches “\(trimmedQuery)”.",
                        fillsBackground: false,
                        placement: .scroll
                    )
                } else {
                    resultsSection
                }
            }
            .padding(.horizontal, AppLayout.screen)
            .padding(.top, AppLayout.screenTop)
            .padding(.bottom, AppLayout.screenBottom)
            .appReadableWidth()
        }
        .background(AppTheme.background.ignoresSafeArea())
        .navigationTitle("Search")
        .navigationBarTitleDisplayMode(.inline)
        .hidesSystemTabBar()
        .toolbar(.visible, for: .navigationBar)
        .onAppear { isSearchFocused = true }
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

    private var searchField: some View {
        HStack(spacing: 10) {
            AppIcon(.search)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(AppTheme.textSecondary)

            TextField("Title, note, category, or amount", text: $query)
                .font(.app(size: 15, weight: .medium))
                .foregroundStyle(AppTheme.textPrimary)
                .focused($isSearchFocused)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)

            if !query.isEmpty {
                Button {
                    query = ""
                    isSearchFocused = true
                } label: {
                    AppIcon(.circleX)
                        .font(.system(size: 16))
                        .foregroundStyle(AppTheme.textSecondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 44)
        .background(AppTheme.inputSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var resultsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(results.count == 1 ? "1 transaction" : "\(results.count) transactions")
                .font(.app(size: AppType.title, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)

            GroupedTransactionList(
                transactions: results,
                onDelete: requestDelete
            )
        }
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
        SearchTransactionsView()
    }
    .environment(TransactionStore())
    .preferredColorScheme(.light)
}
