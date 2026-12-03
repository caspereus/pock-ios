//
//  AccountRow.swift
//  Pock
//

import SwiftUI

struct AccountRow: View {
    let account: Account
    let balanceText: String
    var showsChevron: Bool = true
    var showsMainBadge: Bool = true

    var body: some View {
        HStack(spacing: AppLayout.rowIconSpacing) {
            AccountIconBadge(account: account, size: AppLayout.rowIcon)

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) {
                    Text(account.displayName)
                        .font(.app(size: AppType.headline, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(1)

                    if showsMainBadge, account.isMain {
                        Text("Main")
                            .font(.app(size: AppType.caption, weight: .semibold))
                            .foregroundStyle(AppTheme.accent)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(AppTheme.accentSoft, in: Capsule())
                    }
                }

                Text(account.typeSubtitle)
                    .font(.app(size: AppType.subhead, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Text(balanceText)
                .font(.app(size: AppType.amount, weight: .semibold, design: .rounded))
                .foregroundStyle(account.isLiability ? AppTheme.expense : AppTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .privacySensitive()

            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary.opacity(0.55))
            }
        }
        .appRow()
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        var parts = [account.displayName, account.typeSubtitle, balanceText]
        if account.isMain { parts.append("Main account") }
        return parts.joined(separator: ", ")
    }
}
