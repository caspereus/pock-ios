//
//  RecurringRow.swift
//  Pock
//

import SwiftUI

struct RecurringRow: View {
    let item: RecurringTransaction
    let formattedAmount: String

    var body: some View {
        HStack(spacing: AppLayout.rowIconSpacing) {
            CategoryIcon(category: item.category, size: AppLayout.listIcon)

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 5) {
                    Text(item.title)
                        .font(.app(size: AppType.headline, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(1)

                    if !item.isActive {
                        Text("Paused")
                            .font(.app(size: 10, weight: .semibold))
                            .foregroundStyle(AppTheme.textSecondary)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(AppTheme.track, in: Capsule())
                    }
                }

                Text(item.isActive ? "\(item.frequency.title) · \(statusText)" : item.frequency.summary)
                    .font(.app(size: AppType.subhead, weight: .medium))
                    .foregroundStyle(statusColor)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            AppMoneyText(
                text: formattedAmount,
                style: .entry(size: AppType.title),
                color: item.type == .income ? AppTheme.income : AppTheme.textPrimary,
                privacySensitive: false,
                minimumScaleFactor: 1
            )
            .fixedSize(horizontal: true, vertical: false)
        }
        .appRow()
    }

    private var statusText: String {
        item.statusLabel()
    }

    private var statusColor: Color {
        if !item.isActive { return AppTheme.textSecondary }
        if statusText == "Due today" { return AppTheme.caution }
        return AppTheme.textSecondary
    }
}
