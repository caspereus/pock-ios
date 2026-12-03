//
//  BudgetCategoryDetailView.swift
//  Pock
//

import SwiftUI

struct BudgetCategoryDetailView: View {
    @Environment(TransactionStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let category: SpendCategory
    let periodDate: Date
    var period: BudgetPeriod = .monthly

    @State private var showEdit = false
    @State private var showRemoveConfirm = false
    @State private var selectedTransaction: Transaction?

    private var calendar: Calendar { .current }

    private var periodInterval: DateInterval {
        period.interval(containing: periodDate, calendar: calendar)
    }

    private var envelope: BudgetEnvelope? {
        store.budgetEnvelopes(for: period, around: periodDate, calendar: calendar)
            .first { $0.category == category }
    }

    private var transactions: [Transaction] {
        store.transactions(in: periodInterval)
            .filter { $0.countsAsSpending && $0.category == category }
            .sorted { $0.date > $1.date }
    }

    var body: some View {
        Group {
            if let envelope {
                ScrollView {
                    VStack(alignment: .leading, spacing: AppLayout.detailSection) {
                        progressHeader(envelope)
                        metrics(envelope)
                        activity
                        AppDestructiveActionButton("Remove budget") {
                            showRemoveConfirm = true
                        }
                    }
                    .padding(.horizontal, AppLayout.screen)
                    .padding(.top, AppLayout.pageContentTop)
                    .padding(.bottom, AppLayout.screenBottom)
                    .appReadableWidth()
                }
            } else {
                FullPageEmptyState(icon: .wallet, title: "Budget not found")
            }
        }
        .background(AppTheme.background.ignoresSafeArea())
        .navigationTitle(category.title)
        .navigationBarTitleDisplayMode(.inline)
        .hidesSystemTabBar()
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Edit") { showEdit = true }
                    .disabled(envelope == nil)
            }
        }
        .sheet(isPresented: $showEdit) {
            EditCategoryBudgetView(category: category)
        }
        .sheet(item: $selectedTransaction) { transaction in
            TransactionDetailView(transactionID: transaction.id)
        }
        .deleteConfirmSheet(
            "Remove this budget?",
            isPresented: $showRemoveConfirm,
            message: "Clears the limit. Transactions stay.",
            confirmTitle: "Remove"
        ) {
            store.clearBudget(for: category)
            dismiss()
        }
    }

    private func progressHeader(_ envelope: BudgetEnvelope) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                CategoryIcon(category: category, size: 40)

                VStack(alignment: .leading, spacing: 4) {
                    Text("\(Int((envelope.progress * 100).rounded()))%")
                        .font(.app(size: AppType.display, weight: .bold, design: .rounded))
                        .foregroundStyle(envelope.isOver ? AppTheme.expense : AppTheme.textPrimary)
                        .contentTransition(.numericText())

                    Text(statusCaption(envelope))
                        .font(.app(size: AppType.subhead, weight: .medium))
                        .foregroundStyle(envelope.isOver ? AppTheme.expense : AppTheme.textSecondary)
                }

                Spacer(minLength: 0)
            }

            ProgressTrack(
                progress: envelope.progress,
                color: envelope.isOver ? category.color : envelope.tintColor,
                height: 8
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .appOutlined()
    }

    private func statusCaption(_ envelope: BudgetEnvelope) -> String {
        let periodNoun = envelope.period == .weekly ? "week" : "month"
        if envelope.isOver {
            return "Over by \(store.display(abs(envelope.remaining)))"
        }
        if envelope.isNearLimit {
            return "Almost at the limit"
        }
        if envelope.spent == 0 {
            return "Nothing spent yet this \(periodNoun)"
        }
        return "\(store.display(envelope.remaining)) left this \(periodNoun)"
    }

    private func metrics(_ envelope: BudgetEnvelope) -> some View {
        AppMetricGroup {
            AppMetricRow(title: "Spent", value: store.display(envelope.spent), verticalPadding: 10)
            AppMetricDivider()
            AppMetricRow(
                title: envelope.isOver ? "Over" : "Left",
                value: store.display(abs(envelope.remaining)),
                valueColor: envelope.isOver ? AppTheme.expense : AppTheme.textPrimary,
                verticalPadding: 10
            )
            AppMetricDivider()
            AppMetricRow(title: "Limit", value: store.display(envelope.limit), verticalPadding: 10)
        }
    }

    private var activity: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(period.thisPeriodTitle)
                .font(.app(size: AppType.title, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)

            AppGrouped {
                if transactions.isEmpty {
                    FullPageEmptyState(
                        title: period.emptyExpensesTitle(categoryName: category.title.lowercased()),
                        fillsBackground: false,
                        placement: .section
                    )
                } else {
                    ForEach(transactions) { transaction in
                        Button {
                            selectedTransaction = transaction
                        } label: {
                            transactionRow(transaction)
                        }
                        .buttonStyle(.plain)
                        .appRowSeparator(visible: !transactions.isLast(transaction), inset: AppLayout.rowH)
                    }
                }
            }
        }
    }

    private func transactionRow(_ transaction: Transaction) -> some View {
        HStack(spacing: AppLayout.rowIconSpacing) {
            VStack(alignment: .leading, spacing: 2) {
                Text(transaction.title)
                    .font(.app(size: AppType.headline, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)
                Text(transaction.date, format: .dateTime.month(.abbreviated).day())
                    .font(.app(size: AppType.caption, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
            }

            Spacer(minLength: 8)

            Text("−\(store.display(transaction.amount))")
                .font(.app(size: AppType.amount, weight: .semibold, design: .rounded))
                .foregroundStyle(AppTheme.textPrimary)
        }
        .appRow()
    }

}

#Preview {
    NavigationStack {
        BudgetCategoryDetailView(category: .food, periodDate: .now, period: .monthly)
    }
    .environment(TransactionStore())
    .preferredColorScheme(.light)
}
