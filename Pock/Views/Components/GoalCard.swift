//
//  GoalCard.swift
//  Pock
//

import SwiftUI

struct GoalCard: View {
    let goal: FinancialGoal
    let savedText: String
    let targetText: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: AppLayout.rowIconSpacing) {
                GoalKindIcon(kind: goal.kind, size: 40)

                VStack(alignment: .leading, spacing: 2) {
                    Text(goal.name)
                        .font(.app(size: AppType.headline, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(1)

                    HStack(spacing: 6) {
                        Text(goal.kind.title)
                            .foregroundStyle(AppTheme.textSecondary)

                        if goal.isCompleted {
                            Text("·")
                                .foregroundStyle(AppTheme.textSecondary)
                            Text("Done")
                                .foregroundStyle(AppTheme.income)
                        } else if let label = goal.deadlineLabel() {
                            Text("·")
                                .foregroundStyle(AppTheme.textSecondary)
                            Text(label)
                                .foregroundStyle(goal.isOverdue ? AppTheme.expense : AppTheme.textSecondary)
                        }
                    }
                    .font(.app(size: AppType.subhead, weight: .medium))
                    .lineLimit(1)
                }

                Spacer(minLength: 8)

                Text("\(Int((goal.progress * 100).rounded()))%")
                    .font(.app(size: AppType.amount, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.textPrimary)
                    .contentTransition(.numericText())
            }

            ProgressTrack(progress: goal.progress, color: goal.kind.color)

            HStack(spacing: 4) {
                AppMoneyText(text: savedText, privacySensitive: false)
                Text("of")
                    .font(.app(size: AppType.amount, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
                AppMoneyText(text: targetText, color: AppTheme.textSecondary, privacySensitive: false)
                Spacer(minLength: 0)
            }
        }
        .appRow()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(goal.name), \(goal.kind.title), \(Int((goal.progress * 100).rounded())) percent, \(savedText) of \(targetText)")
    }
}
