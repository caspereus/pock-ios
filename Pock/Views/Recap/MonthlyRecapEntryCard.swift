//
//  MonthlyRecapEntryCard.swift
//  Pock
//

import SwiftUI

/// Compact recap entry — Insight uses a splash chip; Home header uses a frosted chip
/// so it stays clear on the blue header wash.
struct MonthlyRecapEntryCard: View {
    enum Style {
        /// On Insight’s light background.
        case insight
        /// On Home’s splash / trip / Plus header — no nested blue fill.
        case onHeader
    }

    let data: MonthlyRecapData
    var style: Style = .insight
    var onOpen: () -> Void
    var onDismiss: (() -> Void)? = nil

    private let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)

    var body: some View {
        HStack(spacing: 0) {
            Button(action: onOpen) {
                HStack(spacing: 10) {
                    Text(L10n.string("Your \(data.monthName) Recap"))
                        .font(.app(size: AppType.footnote, weight: .semibold))
                        .foregroundStyle(AppTheme.headerPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)

                    Spacer(minLength: 6)

                    Text(data.compactTotalText)
                        .font(.app(size: AppType.caption, weight: .medium))
                        .foregroundStyle(AppTheme.headerMuted)
                        .lineLimit(1)

                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(AppTheme.headerSecondary)
                }
                .padding(.leading, 12)
                .padding(.trailing, onDismiss == nil ? 12 : 4)
                .padding(.vertical, style == .onHeader ? 9 : 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.appPress(scale: 0.985, opacity: 0.92, duration: 0.18))
            .accessibilityLabel(L10n.string("Your \(data.monthName) Recap"))
            .accessibilityHint(L10n.string("Opens your monthly spending story"))
            .accessibilityValue(data.compactTotalText)

            if let onDismiss {
                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(AppTheme.headerSecondary)
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.trailing, 6)
                .accessibilityLabel(L10n.string("Dismiss"))
                .accessibilityHint(L10n.string("Hides this month’s recap"))
            }
        }
        .background { background }
        .overlay { border }
        .clipShape(shape)
    }

    @ViewBuilder
    private var background: some View {
        switch style {
        case .insight:
            shape.fill(AppTheme.splashGradient)
        case .onHeader:
            // Frosted control on the existing header wash — never another blue slab.
            shape.fill(AppTheme.headerControlFill)
        }
    }

    @ViewBuilder
    private var border: some View {
        switch style {
        case .insight:
            EmptyView()
        case .onHeader:
            shape.strokeBorder(Color.white.opacity(0.22), lineWidth: 1)
        }
    }
}
