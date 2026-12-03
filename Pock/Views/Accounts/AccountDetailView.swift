//
//  AccountDetailView.swift
//  Pock
//

import SwiftUI

struct AccountDetailView: View {
    @Environment(TransactionStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let accountID: UUID

    @State private var showTransfer = false
    @State private var showAdjust = false
    @State private var showDeleteConfirm = false
    @State private var includeInNetWorth = true
    @State private var isMain = false

    private var account: Account? {
        store.account(id: accountID)
    }

    private var recent: [Transaction] {
        store.recentTransactions.filter { $0.accountID == accountID }.prefix(8).map { $0 }
    }

    var body: some View {
        Group {
            if let account {
                ScrollView {
                    VStack(alignment: .leading, spacing: AppLayout.section) {
                        hero(account)
                        actions
                        settings
                        if !recent.isEmpty {
                            recentSection
                        }
                        AppDestructiveActionButton("Delete account") {
                            showDeleteConfirm = true
                        }
                    }
                    .padding(.horizontal, AppLayout.screen)
                    .padding(.top, AppLayout.pageContentTop)
                    .padding(.bottom, AppLayout.screenBottom)
                    .appReadableWidth()
                }
                .background(AppTheme.background.ignoresSafeArea())
                .onAppear {
                    includeInNetWorth = account.includeInNetWorth
                    isMain = account.isMain
                }
                .onChange(of: includeInNetWorth) { _, value in
                    guard var updated = self.account, updated.includeInNetWorth != value else { return }
                    updated.includeInNetWorth = value
                    store.updateAccount(updated)
                }
                .onChange(of: isMain) { _, value in
                    guard var updated = self.account, updated.isMain != value else { return }
                    if value {
                        store.setMainAccount(updated)
                    } else {
                        updated.isMain = false
                        store.updateAccount(updated)
                    }
                }
            } else {
                FullPageEmptyState(icon: .wallet, title: "Account removed")
            }
        }
        .navigationTitle(account?.displayName ?? "Account")
        .navigationBarTitleDisplayMode(.inline)
        .hidesSystemTabBar()
        .sheet(isPresented: $showTransfer) {
            if let account {
                TransferAccountView(fromAccountID: account.id)
            }
        }
        .sheet(isPresented: $showAdjust) {
            if let account {
                AdjustAccountBalanceView(accountID: account.id)
            }
        }
        .deleteConfirmSheet(
            "Delete this account?",
            isPresented: $showDeleteConfirm,
            message: account.map {
                removedItemMessage(title: $0.displayName, amount: store.display($0.balance))
            }
        ) {
            if let account {
                store.deleteAccount(account)
                dismiss()
            }
        }
    }

    private func hero(_ account: Account) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                AccountIconBadge(account: account, size: 40)
                Text(account.typeSubtitle)
                    .font(.app(size: AppType.headline, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
                Spacer(minLength: 0)
            }

            AppMoneyText(
                text: store.display(account.balance),
                style: .hero,
                color: account.isLiability ? AppTheme.expense : AppTheme.textPrimary
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(AppLayout.card)
        .appGrouped()
    }

    private var actions: some View {
        HStack(spacing: 10) {
            AppDetailActionButton("Transfer", icon: .arrowsExchange) {
                showTransfer = true
            }
            AppDetailActionButton("Adjust", icon: .adjustments) {
                showAdjust = true
            }
        }
    }

    private var settings: some View {
        VStack(spacing: 0) {
            Toggle("Main account", isOn: $isMain)
                .font(.app(size: AppType.headline, weight: .semibold))
                .tint(AppTheme.accent)
                .appRow()

            Divider().padding(.leading, AppLayout.separatorInset)

            Toggle("Include in Net Worth", isOn: $includeInNetWorth)
                .font(.app(size: AppType.headline, weight: .semibold))
                .tint(AppTheme.accent)
                .appRow()
        }
        .appGrouped()
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Recent")
                .font(.app(size: AppType.title, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)

            VStack(spacing: 0) {
                ForEach(Array(recent.enumerated()), id: \.element.id) { index, transaction in
                    TransactionRow(
                        transaction: transaction,
                        formattedAmount: transaction.signedAmountText(store.display(transaction.amount)),
                        showsDate: true,
                        subtitleStyle: .category
                    )
                    .appRowSeparator(
                        visible: index < recent.count - 1,
                        inset: AppLayout.listSeparatorInset
                    )
                }
            }
            .appGrouped()
        }
    }
}
