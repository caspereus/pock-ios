//
//  GoalsView.swift
//  Pock
//

import SwiftUI

enum GoalListFilter: String, CaseIterable, Identifiable {
    case active
    case completed

    var id: String { rawValue }

    var title: String {
        switch self {
        case .active: "Active"
        case .completed: "Done"
        }
    }
}

struct GoalsView: View {
    @Environment(TransactionStore.self) private var store
    @Environment(\.proStore) private var proStore
    @State private var listFilter: GoalListFilter = .active
    @State private var showAddGoal = false
    @State private var showUpgrade = false
    @State private var goalPendingDelete: FinancialGoal?
    @State private var showDeleteConfirm = false

    private var displayedGoals: [FinancialGoal] {
        switch listFilter {
        case .active: store.activeGoals
        case .completed: store.completedGoals
        }
    }

    var body: some View {
        Group {
            if store.goals.isEmpty {
                FullPageEmptyState(
                    icon: .flag,
                    illustration: .goals,
                    title: "No goals yet"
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
        .navigationTitle("Goals")
        .navigationBarTitleDisplayMode(.inline)
        .hidesSystemTabBar()
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    requestAddGoal()
                } label: {
                    Label { Text("Add") } icon: { AppIcon(.plus) }
                }
                .tint(AppTheme.textPrimary)
                .accessibilityLabel("Add goal")
            }
        }
        .fullScreenCover(isPresented: $showAddGoal) {
            AddGoalView()
        }
        .upgradeProSheet($showUpgrade)
        .deleteConfirmSheet(
            "Delete this goal?",
            isPresented: $showDeleteConfirm,
            message: "Progress and activity will be lost."
        ) {
            if let goal = goalPendingDelete {
                store.deleteGoal(goal)
            }
            goalPendingDelete = nil
        }
    }

    private func requestAddGoal() {
        guard proStore.allows(.goals, used: store.goals.count, demo: store.isDemoMode) else {
            showUpgrade = true
            return
        }
        showAddGoal = true
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: AppLayout.stack) {
            FreeLimitBanner(
                limit: .goals,
                used: store.goals.count,
                demo: store.isDemoMode
            ) {
                showUpgrade = true
            }

            overviewCard
        }
    }

    private var overviewCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Total saved")
                    .font(.app(size: AppType.headline, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
                Spacer()
                Text("\(Int((overallProgress * 100).rounded()))%")
                    .font(.app(size: AppType.headline, weight: .semibold, design: .rounded))
                    .foregroundStyle(AppTheme.textPrimary)
            }

            AppMoneyText(
                text: store.display(store.totalGoalSaved),
                style: .hero,
                privacySensitive: false
            )

            ProgressTrack(progress: overallProgress, color: AppTheme.accent)

            Text("of \(store.display(store.totalGoalTarget))")
                .font(.app(size: AppType.footnote, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(AppLayout.card)
        .appGrouped()
    }

    private var overallProgress: Double {
        guard store.totalGoalTarget > 0 else { return 0 }
        return min(store.totalGoalSaved / store.totalGoalTarget, 1)
    }

    private var listSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            filterPicker

            if displayedGoals.isEmpty {
                FullPageEmptyState(
                    title: listFilter == .active ? "No active goals." : "No completed goals yet.",
                    fillsBackground: false,
                    placement: .section
                )
            } else {
                AppGrouped {
                    ForEach(displayedGoals) { goal in
                        NavigationLink {
                            GoalDetailView(goalID: goal.id)
                        } label: {
                            GoalCard(
                                goal: goal,
                                savedText: store.display(goal.savedAmount),
                                targetText: store.display(goal.targetAmount)
                            )
                        }
                        .buttonStyle(.plain)
                        .appRowSeparator(visible: !displayedGoals.isLast(goal), inset: 68)
                        .contextMenu {
                            Button(role: .destructive) {
                                goalPendingDelete = goal
                                showDeleteConfirm = true
                            } label: {
                                Label { Text("Delete") } icon: { AppIcon(.trash) }
                            }
                        }
                    }
                }
            }
        }
    }

    private var filterPicker: some View {
        AppSegmentedPicker(
            options: Array(GoalListFilter.allCases),
            selection: $listFilter,
            title: { $0.title },
            tint: proStore.headerStyle.themeTint,
            label: "Goal filter"
        )
        .frame(maxWidth: .infinity)
        .sensoryFeedback(.selection, trigger: listFilter)
    }

}

#Preview {
    NavigationStack {
        GoalsView()
    }
    .environment(TransactionStore())
    .preferredColorScheme(.light)
}
