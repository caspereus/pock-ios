//
//  AccountsView.swift
//  Pock
//

import SwiftUI

struct AccountsView: View {
    @Environment(TransactionStore.self) private var store

    @State private var showAddAccount = false
    @State private var accountPendingDelete: Account?
    @State private var showDeleteConfirm = false

    private var groupedAccounts: [(AccountType, [Account])] {
        var buckets: [AccountType: [Account]] = [:]
        for account in store.sortedAccounts {
            let key = sectionType(for: account.type)
            buckets[key, default: []].append(account)
        }
        return AccountType.filterCases.compactMap { type in
            guard let items = buckets[type], !items.isEmpty else { return nil }
            return (type, items)
        }
    }

    private var netWorthTotal: Double {
        store.totalAccountsIncludedInNetWorth
    }

    private var excludedFromNetWorth: Double {
        max(0, store.totalAccountsBalance - netWorthTotal)
    }

    var body: some View {
        Group {
            if store.accounts.isEmpty {
                FullPageEmptyState(
                    icon: .wallet,
                    illustration: .accounts,
                    title: "No accounts yet",
                    actionTitle: "Add account",
                    action: { showAddAccount = true }
                )
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: AppLayout.section) {
                        summaryCard
                        accountsSection
                    }
                    .padding(.horizontal, AppLayout.screen)
                    .padding(.top, AppLayout.pageContentTop)
                    .padding(.bottom, AppLayout.screenBottom)
                    .appReadableWidth()
                }
                .background(AppTheme.background.ignoresSafeArea())
            }
        }
        .navigationTitle("Accounts")
        .navigationBarTitleDisplayMode(.inline)
        .hidesSystemTabBar()
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showAddAccount = true
                } label: {
                    Label { Text("Add") } icon: { AppIcon(.plus) }
                }
                .tint(AppTheme.textPrimary)
                .accessibilityLabel("Add account")
            }
        }
        .sheet(isPresented: $showAddAccount) {
            AddAccountView()
        }
        .deleteConfirmSheet(
            "Delete this account?",
            isPresented: $showDeleteConfirm,
            message: accountPendingDelete.map {
                removedItemMessage(title: $0.displayName, amount: store.display($0.balance))
            }
        ) {
            if let account = accountPendingDelete {
                store.deleteAccount(account)
            }
            accountPendingDelete = nil
        }
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Net worth")
                .font(.app(size: AppType.headline, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)

            AppMoneyText(
                text: store.display(netWorthTotal),
                style: .hero
            )

            if excludedFromNetWorth > 0 {
                Text("\(store.display(excludedFromNetWorth)) excluded")
                    .font(.app(size: AppType.footnote, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
                    .privacySensitive()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(AppLayout.card)
        .appGrouped()
    }

    private var accountsSection: some View {
        VStack(alignment: .leading, spacing: AppLayout.section) {
            ForEach(groupedAccounts, id: \.0) { type, accounts in
                accountGroup(type: type, accounts: accounts)
            }
        }
    }

    private func accountGroup(type: AccountType, accounts: [Account]) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(type.filterTitle)
                    .font(.app(size: AppType.footnote, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary)
                Spacer(minLength: 8)
                Text(store.display(sectionTotal(accounts)))
                    .font(.app(size: AppType.footnote, weight: .semibold, design: .rounded))
                    .foregroundStyle(type.isLiability ? AppTheme.expense : AppTheme.textSecondary)
                    .privacySensitive()
            }
            .padding(.horizontal, 4)

            AppGrouped {
                ForEach(Array(accounts.enumerated()), id: \.element.id) { index, account in
                    NavigationLink {
                        AccountDetailView(accountID: account.id)
                    } label: {
                        AccountRow(
                            account: account,
                            balanceText: store.display(account.balance),
                            showsChevron: false
                        )
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button(role: .destructive) {
                            accountPendingDelete = account
                            showDeleteConfirm = true
                        } label: {
                            Label { Text("Delete") } icon: { AppIcon(.trash) }
                        }
                    }
                    .appRowSeparator(visible: index < accounts.count - 1)
                }
            }
        }
    }

    private func sectionType(for type: AccountType) -> AccountType {
        AccountType.filterCases.first(where: { type.matchesFilter($0) }) ?? .other
    }

    private func sectionTotal(_ accounts: [Account]) -> Double {
        accounts.reduce(0) { partial, account in
            if account.isLiability {
                return partial + abs(account.balance)
            }
            return partial + account.balance
        }
    }
}
