//
//  RecurringTransactionsView.swift
//  Pock
//

import SwiftUI

enum RecurringListFilter: String, CaseIterable, Identifiable {
    case active
    case paused

    var id: String { rawValue }

    var title: String {
        switch self {
        case .active: "Active"
        case .paused: "Paused"
        }
    }
}

struct RecurringTransactionsView: View {
    @Environment(TransactionStore.self) private var store
    @Environment(\.proStore) private var proStore

    @State private var listFilter: RecurringListFilter = .active
    @State private var showAdd = false
    @State private var showUpgrade = false
    @State private var itemPendingDelete: RecurringTransaction?
    @State private var showDeleteConfirm = false

    private var displayedItems: [RecurringTransaction] {
        switch listFilter {
        case .active: store.activeRecurrings
        case .paused: store.pausedRecurrings
        }
    }

    var body: some View {
        Group {
            if store.recurrings.isEmpty {
                FullPageEmptyState(
                    icon: .repeat,
                    illustration: .recurring,
                    title: "No recurring transactions"
                )
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: AppLayout.section) {
                        header
                        listSection
                    }
                    .padding(.horizontal, AppLayout.screen)
                    .padding(.top, AppLayout.pageContentTop)
                    .padding(.bottom, AppLayout.screenBottom)
                    .appReadableWidth()
                }
                .background(AppTheme.background.ignoresSafeArea())
            }
        }
        .navigationTitle("Recurring")
        .navigationBarTitleDisplayMode(.inline)
        .hidesSystemTabBar()
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    requestAddRecurring()
                } label: {
                    Label { Text("Add") } icon: { AppIcon(.plus) }
                }
                .tint(AppTheme.textPrimary)
                .accessibilityLabel("Add recurring transaction")
            }
        }
        .fullScreenCover(isPresented: $showAdd) {
            AddTransactionView(initialFrequency: .monthly)
        }
        .upgradeProSheet($showUpgrade)
        .deleteConfirmSheet(
            "Delete this repeat?",
            isPresented: $showDeleteConfirm,
            message: "Past entries stay. Repeats stop."
        ) {
            deletePending()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: AppLayout.stack) {
            FreeLimitBanner(
                limit: .recurring,
                used: store.recurrings.count,
                demo: store.isDemoMode
            ) {
                showUpgrade = true
            }

            overviewCard
        }
    }

    private var overviewCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("This month")
                .font(.app(size: AppType.headline, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)

            AppMoneyText(
                text: store.display(monthRecurringTotal, signed: true),
                style: .hero,
                color: monthRecurringTotal > 0 ? AppTheme.income : AppTheme.textPrimary,
                privacySensitive: false
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(AppLayout.card)
        .appGrouped()
    }

    private var monthRecurringTotal: Double {
        store.activeRecurrings.reduce(0) { $0 + $1.signedAmount }
    }

    private var listSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            filterPicker

            if displayedItems.isEmpty {
                FullPageEmptyState(
                    title: listFilter == .active ? "Nothing active right now." : "Nothing paused.",
                    fillsBackground: false,
                    placement: .section
                )
            } else {
                AppGrouped {
                    ForEach(displayedItems) { item in
                        SwipeToDelete {
                            itemPendingDelete = item
                            showDeleteConfirm = true
                        } content: {
                            NavigationLink {
                                RecurringDetailView(recurringID: item.id)
                            } label: {
                                RecurringRow(
                                    item: item,
                                    formattedAmount: signedText(for: item)
                                )
                            }
                            .buttonStyle(.plain)
                            .appRowSeparator(
                                visible: !displayedItems.isLast(item),
                                inset: AppLayout.listSeparatorInset
                            )
                        }
                    }
                }
            }
        }
    }

    private var filterPicker: some View {
        AppSegmentedPicker(
            options: Array(RecurringListFilter.allCases),
            selection: $listFilter,
            title: { $0.title },
            tint: proStore.headerStyle.themeTint,
            label: "Recurring filter"
        )
        .frame(maxWidth: .infinity)
        .sensoryFeedback(.selection, trigger: listFilter)
    }

    private func requestAddRecurring() {
        guard proStore.allows(.recurring, used: store.recurrings.count, demo: store.isDemoMode) else {
            showUpgrade = true
            return
        }
        showAdd = true
    }

    private func signedText(for item: RecurringTransaction) -> String {
        let value = store.display(item.amount)
        return item.type == .income ? "+\(value)" : "−\(value)"
    }

    private func deletePending() {
        guard let item = itemPendingDelete else { return }
        store.deleteRecurring(item)
        itemPendingDelete = nil
    }
}

#Preview {
    NavigationStack {
        RecurringTransactionsView()
    }
    .environment(TransactionStore())
    .preferredColorScheme(.light)
}
