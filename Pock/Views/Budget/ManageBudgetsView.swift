//
//  ManageBudgetsView.swift
//  Pock
//

import SwiftUI

struct ManageBudgetsView: View {
    @Environment(TransactionStore.self) private var store
    @Environment(\.proStore) private var proStore

    @State private var showAddBudget = false
    @State private var showBulkSet = false
    @State private var editCategory: SpendCategory?
    @State private var envelopePendingRemove: BudgetEnvelope?
    @State private var showRemoveConfirm = false
    @State private var showUpgrade = false

    private var envelopes: [BudgetEnvelope] {
        store.budgetEnvelopes(around: .now)
            .sorted { $0.category.title.localizedCaseInsensitiveCompare($1.category.title) == .orderedAscending }
    }

    private var canAddMore: Bool {
        !store.unbudgetedExpenseCategories.isEmpty
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                FreeLimitBanner(
                    limit: .budgets,
                    used: store.budgetLimits.count,
                    demo: store.isDemoMode
                ) {
                    showUpgrade = true
                }

                if envelopes.isEmpty {
                    FullPageEmptyState(
                        icon: .adjustments,
                        title: "No category limits yet",
                        actionTitle: "Set budgets",
                        action: { showBulkSet = true },
                        fillsBackground: false,
                        placement: .section
                    )
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        AppGroupedSectionLabel(
                            envelopes.count == 1 ? "1 limit" : "\(envelopes.count) limits"
                        )

                        AppGrouped {
                            ForEach(envelopes) { envelope in
                                Button {
                                    editCategory = envelope.category
                                } label: {
                                    limitRow(envelope)
                                }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button {
                                        editCategory = envelope.category
                                    } label: {
                                        Label { Text("Edit limit") } icon: { AppIcon(.pencil) }
                                    }
                                    Button(role: .destructive) {
                                        requestRemove(envelope)
                                    } label: {
                                        Label { Text("Remove") } icon: { AppIcon(.trash) }
                                    }
                                }
                                .appRowSeparator(visible: !envelopes.isLast(envelope), inset: 56)
                            }
                        }

                        Button {
                            showBulkSet = true
                        } label: {
                            Label { Text("Edit all at once") } icon: { AppIcon(.listDetails, size: 16) }
                                .font(.app(size: AppType.subhead, weight: .semibold))
                                .foregroundStyle(AppTheme.accent)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(AppTheme.inset, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 4)
                        .accessibilityHint("Set several category limits in one screen")

                        Text("Tap a category to change one limit, or edit all at once.")
                            .font(.app(size: AppType.caption, weight: .medium))
                            .foregroundStyle(AppTheme.textSecondary)
                            .padding(.horizontal, 4)
                    }
                }
            }
            .padding(.horizontal, AppLayout.screen)
            .padding(.top, AppLayout.screenTop)
            .padding(.bottom, AppLayout.screenBottom)
            .appReadableWidth()
        }
        .background(AppTheme.background.ignoresSafeArea())
        .navigationTitle("Manage budgets")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarVisibility(.visible, for: .navigationBar)
        .hidesSystemTabBar()
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button {
                        requestAdd()
                    } label: {
                        Label { Text("Add one") } icon: { AppIcon(.plus) }
                    }
                    .disabled(!canAddMore)

                    Button {
                        showBulkSet = true
                    } label: {
                        Label { Text("Edit all") } icon: { AppIcon(.listDetails) }
                    }
                } label: {
                    AppIcon(.plus)
                        .font(.system(size: 17, weight: .semibold))
                }
                .accessibilityLabel("Set budgets")
            }
        }
        .sheet(isPresented: $showAddBudget) {
            EditCategoryBudgetView()
        }
        .sheet(isPresented: $showBulkSet) {
            SetBudgetsBulkView()
        }
        .sheet(item: $editCategory) { category in
            EditCategoryBudgetView(category: category)
        }
        .upgradeProSheet($showUpgrade)
        .deleteConfirmSheet(
            "Remove this budget?",
            isPresented: $showRemoveConfirm,
            message: envelopePendingRemove.map { item -> LocalizedStringKey in
                "Clears the \(item.category.title) limit."
            },
            confirmTitle: "Remove"
        ) {
            removePendingEnvelope()
        }
    }

    private func limitRow(_ envelope: BudgetEnvelope) -> some View {
        HStack(spacing: AppLayout.rowIconSpacing) {
            CategoryIcon(category: envelope.category, size: AppLayout.compactIcon)

            VStack(alignment: .leading, spacing: 2) {
                Text(envelope.category.title)
                    .font(.app(size: AppType.headline, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)

                Text(envelope.period.limitLabel)
                    .font(.app(size: AppType.caption, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
            }

            Spacer(minLength: 8)

            Text(store.display(envelope.limit))
                .font(.app(size: AppType.headline, weight: .semibold, design: .rounded))
                .foregroundStyle(AppTheme.textPrimary)
                .monospacedDigit()
                .privacySensitive()

            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(AppTheme.textSecondary.opacity(0.55))
        }
        .appRow()
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "\(envelope.category.title), \(store.format(envelope.limit)) \(envelope.period.title.lowercased()) limit"
        )
        .accessibilityHint("Edit limit")
    }

    private func requestAdd() {
        guard canAddMore else { return }
        guard proStore.allows(.budgets, used: store.budgetLimits.count, demo: store.isDemoMode) else {
            showUpgrade = true
            return
        }
        showAddBudget = true
    }

    private func requestRemove(_ envelope: BudgetEnvelope) {
        envelopePendingRemove = envelope
        showRemoveConfirm = true
    }

    private func removePendingEnvelope() {
        guard let envelope = envelopePendingRemove else { return }
        store.clearBudget(for: envelope.category)
        envelopePendingRemove = nil
    }
}

#Preview {
    NavigationStack {
        ManageBudgetsView()
    }
    .environment(TransactionStore())
    .preferredColorScheme(.light)
}
