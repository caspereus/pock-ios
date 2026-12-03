//
//  TransactionRow.swift
//  Pock
//

import SwiftUI

enum TransactionRowSubtitle {
    /// Category · account (Home, History, day lists).
    case categoryAndAccount
    /// Account only — category is already the page context.
    case account
    /// Category only — account is already the page context.
    case category
}

struct TransactionRow: View {
    @Environment(TransactionStore.self) private var store

    let transaction: Transaction
    let formattedAmount: String
    var showsDate: Bool = true
    var showsCategoryIcon: Bool = true
    var subtitleStyle: TransactionRowSubtitle = .categoryAndAccount

    var body: some View {
        HStack(spacing: AppLayout.rowIconSpacing) {
            if showsCategoryIcon {
                CategoryIcon(category: transaction.category, size: AppLayout.listIcon)
            }

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 5) {
                    Text(transaction.title)
                        .font(.app(size: AppType.headline, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(1)

                    if transaction.recurringID != nil {
                        AppIcon(.repeat)
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(AppTheme.textSecondary)
                            .accessibilityLabel("Repeating")
                    }
                }

                if let subtitle {
                    Text(subtitle)
                        .font(.app(size: AppType.subhead, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .trailing, spacing: 1) {
                // Keep row amounts at a fixed size — shrinking made shorter
                // values (e.g. Gojek) look larger than longer ones.
                AppMoneyText(
                    text: formattedAmount,
                    color: transaction.amountTint,
                    privacySensitive: false,
                    minimumScaleFactor: 1
                )
                .fixedSize(horizontal: true, vertical: false)

                if showsDate {
                    Text(transaction.date, format: .dateTime.month(.abbreviated).day())
                        .font(.app(size: AppType.subhead, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }
            .layoutPriority(1)
        }
        .appRow()
    }

    private var accountName: String? {
        store.account(id: transaction.accountID)?.displayName
    }

    private var subtitle: String? {
        switch subtitleStyle {
        case .categoryAndAccount:
            if let accountName {
                return "\(transaction.category.title) · \(accountName)"
            }
            return transaction.category.title
        case .account:
            return accountName
        case .category:
            return transaction.category.title
        }
    }
}
