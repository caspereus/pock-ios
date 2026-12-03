//
//  AssetRow.swift
//  Pock
//

import SwiftUI

struct AssetRow: View {
    let asset: NetWorthAsset
    let valueText: String
    let subtitle: String
    var shareText: String? = nil

    var body: some View {
        HStack(spacing: AppLayout.rowIconSpacing) {
            AssetKindIcon(kind: asset.kind, size: AppLayout.rowIcon)

            VStack(alignment: .leading, spacing: 1) {
                Text(asset.name)
                    .font(.app(size: AppType.headline, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)

                Text(subtitle)
                    .font(.app(size: AppType.subhead, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 1) {
                Text(valueText)
                    .font(.app(size: AppType.amount, weight: .semibold, design: .rounded))
                    .foregroundStyle(asset.kind.isLiability ? AppTheme.expense : AppTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                if let shareText {
                    Text(shareText)
                        .font(.app(size: AppType.caption, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }

            Image(systemName: "chevron.right")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(AppTheme.textSecondary.opacity(0.55))
        }
        .appRow()
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        if let shareText {
            return "\(asset.name), \(subtitle), \(valueText), \(shareText)"
        }
        return "\(asset.name), \(subtitle), \(valueText)"
    }
}
