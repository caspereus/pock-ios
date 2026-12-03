//
//  BudgetCategoryRow.swift
//  Pock
//

import SwiftUI

struct BudgetCategoryRow: View {
    let envelope: BudgetEnvelope
    let spentText: String
    let limitText: String
    let remainingText: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: AppLayout.rowIconSpacing) {
                CategoryIcon(category: envelope.category, size: AppLayout.compactIcon)

                VStack(alignment: .leading, spacing: 1) {
                    Text(envelope.category.title)
                        .font(.app(size: AppType.headline, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(1)

                    Text("\(spentText) of \(limitText)")
                        .font(.app(size: AppType.subhead, weight: .medium, design: .rounded))
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 1) {
                    Text(statusText)
                        .font(.app(size: AppType.footnote, weight: .semibold, design: .rounded))
                        .foregroundStyle(statusColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .contentTransition(.numericText())

                    Text("\(percentLabel)")
                        .font(.app(size: AppType.caption, weight: .medium, design: .rounded))
                        .foregroundStyle(envelope.isNearLimit ? AppTheme.caution : AppTheme.textSecondary)
                }
            }

            ProgressTrack(
                progress: envelope.progress,
                color: envelope.isOver ? envelope.category.color : envelope.tintColor
            )
        }
        .appRow()
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
    }

    private var statusText: String {
        envelope.isOver ? remainingText : "\(remainingText) left"
    }

    private var statusColor: Color {
        if envelope.isOver { AppTheme.expense }
        else if envelope.isNearLimit { AppTheme.caution }
        else { AppTheme.textPrimary }
    }

    private var percentLabel: String {
        if envelope.isNearLimit { return L10n.string("Near limit") }
        return "\(Int((envelope.progress * 100).rounded()))%"
    }

    private var accessibilityText: String {
        if envelope.isOver {
            return "\(envelope.category.title), over budget, \(spentText) of \(limitText)"
        }
        if envelope.isNearLimit {
            return "\(envelope.category.title), near the limit, \(spentText) of \(limitText), \(remainingText) left"
        }
        return "\(envelope.category.title), \(percentLabel), \(spentText) of \(limitText), \(remainingText) left"
    }
}
