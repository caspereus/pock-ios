//
//  GoalDetailView.swift
//  Pock
//

import SwiftUI

struct GoalDetailView: View {
    @Environment(TransactionStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let goalID: UUID

    @State private var contributeMode: ContributeMode?
    @State private var showEdit = false
    @State private var showDeleteConfirm = false

    private var goal: FinancialGoal? {
        store.goal(id: goalID)
    }

    var body: some View {
        Group {
            if let goal {
                ScrollView {
                    VStack(alignment: .leading, spacing: AppLayout.section) {
                        progressHeader(goal)
                        metrics(goal)
                        actions(goal)
                        activity(goal)
                        AppDestructiveActionButton("Delete goal") {
                            showDeleteConfirm = true
                        }
                    }
                    .padding(.horizontal, AppLayout.screen)
                    .padding(.top, AppLayout.screenTop)
                    .padding(.bottom, AppLayout.screenBottom)
                    .appReadableWidth()
                }
            } else {
                FullPageEmptyState(icon: .flagOff, title: "Goal not found")
            }
        }
        .background(AppTheme.background.ignoresSafeArea())
        .navigationTitle(goal?.name ?? "Goal")
        .navigationBarTitleDisplayMode(.inline)
        .hidesSystemTabBar()
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Edit") { showEdit = true }
                    .disabled(goal == nil)
            }
        }
        .sheet(item: $contributeMode) { mode in
            if let goal {
                ContributeToGoalView(goal: goal, mode: mode)
            }
        }
        .fullScreenCover(isPresented: $showEdit) {
            if let goal {
                AddGoalView(goal: goal)
            }
        }
        .deleteConfirmSheet(
            "Delete this goal?",
            isPresented: $showDeleteConfirm,
            message: "Progress and activity will be lost."
        ) {
            if let goal {
                store.deleteGoal(goal)
                dismiss()
            }
        }
    }

    private func progressHeader(_ goal: FinancialGoal) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                GoalKindIcon(kind: goal.kind, size: 40)

                VStack(alignment: .leading, spacing: 4) {
                    Text("\(Int((goal.progress * 100).rounded()))%")
                        .font(.app(size: AppType.display, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.textPrimary)
                        .contentTransition(.numericText())

                    HStack(spacing: 6) {
                        Text(goal.kind.title)
                            .foregroundStyle(AppTheme.textSecondary)

                        if goal.isCompleted {
                            Text("·")
                                .foregroundStyle(AppTheme.textSecondary)
                            Label { Text("Goal reached") } icon: { AppIcon(.circleCheck) }
                                .foregroundStyle(AppTheme.income)
                        } else if let label = goal.deadlineLabel() {
                            Text("·")
                                .foregroundStyle(AppTheme.textSecondary)
                            Text(label)
                                .foregroundStyle(goal.isOverdue ? AppTheme.expense : AppTheme.textSecondary)
                        }
                    }
                    .font(.app(size: AppType.subhead, weight: .medium))
                }

                Spacer(minLength: 0)
            }

            ProgressTrack(progress: goal.progress, color: goal.kind.color, height: 8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .appOutlined()
    }

    private func metrics(_ goal: FinancialGoal) -> some View {
        AppMetricGroup {
            AppMetricRow(title: "Saved", value: store.display(goal.savedAmount))
            AppMetricDivider()
            AppMetricRow(title: "Left", value: store.display(goal.remainingAmount))
            AppMetricDivider()
            AppMetricRow(title: "Target", value: store.display(goal.targetAmount))
        }
    }

    private func actions(_ goal: FinancialGoal) -> some View {
        HStack(spacing: AppLayout.rowIconSpacing) {
            AppDetailActionButton("Add money", icon: .plus, style: .primary) {
                contributeMode = .add
            }
            AppDetailActionButton(
                "Withdraw",
                icon: .minus,
                isEnabled: goal.savedAmount > 0
            ) {
                contributeMode = .withdraw
            }
        }
    }

    private func activity(_ goal: FinancialGoal) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Activity")
                .font(.app(size: AppType.title, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)

            AppGrouped {
                if goal.contributions.isEmpty {
                    FullPageEmptyState(
                        title: "Nothing set aside yet.",
                        subtitle: "Add money to start this goal.",
                        fillsBackground: false,
                        placement: .section
                    )
                } else {
                    ForEach(Array(goal.contributions.sorted { $0.date > $1.date }.enumerated()), id: \.element.id) { index, entry in
                        contributionRow(entry)
                            .appRowSeparator(
                                visible: index < goal.contributions.count - 1,
                                inset: 60
                            )
                    }
                }
            }
        }
    }

    private func contributionRow(_ entry: GoalContribution) -> some View {
        HStack(spacing: AppLayout.rowIconSpacing) {
            AppIcon(entry.isWithdrawal ? .arrowUpRight : .arrowDownLeft)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(entry.isWithdrawal ? AppTheme.expense : AppTheme.income)
                .frame(width: 32, height: 32)
                .background(
                    (entry.isWithdrawal ? AppTheme.expense : AppTheme.income).opacity(0.16),
                    in: Circle()
                )

            VStack(alignment: .leading, spacing: 2) {
                Text(entry.isWithdrawal ? "Withdrawn" : "Added")
                    .font(.app(size: AppType.headline, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                Text(entry.note.isEmpty ? entry.date.formatted(.dateTime.month(.abbreviated).day().year()) : entry.note)
                    .font(.app(size: AppType.caption, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 2) {
                Text("\(entry.isWithdrawal ? "−" : "+")\(store.display(abs(entry.amount)))")
                    .font(.app(size: AppType.amount, weight: .semibold, design: .rounded))
                    .foregroundStyle(entry.isWithdrawal ? AppTheme.expense : AppTheme.income)
                if !entry.note.isEmpty {
                    Text(entry.date, format: .dateTime.month(.abbreviated).day())
                        .font(.app(size: AppType.caption, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }
        }
        .appRow()
    }

}

enum ContributeMode: String, Identifiable {
    case add
    case withdraw

    var id: String { rawValue }

    var title: String {
        switch self {
        case .add: "Add money"
        case .withdraw: "Withdraw"
        }
    }
}

#Preview {
    NavigationStack {
        GoalDetailView(goalID: UUID())
    }
    .environment(TransactionStore())
    .preferredColorScheme(.light)
}
