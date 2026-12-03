//
//  FreeLimitBanner.swift
//  Pock
//

import SwiftUI

/// Progressive free-limit callout. Hidden while plenty of room remains,
/// unless `alwaysVisible` (used for monthly scan quota).
struct FreeLimitBanner: View {
    let limit: ProLimit
    let used: Int
    var demo: Bool = false
    var alwaysVisible: Bool = false
    let onUpgrade: () -> Void

    @Environment(\.proStore) private var proStore

    private var status: FreeLimitStatus {
        proStore.freeLimitStatus(limit, used: used, demo: demo, alwaysVisible: alwaysVisible)
    }

    var body: some View {
        Group {
            switch status {
            case .hidden:
                EmptyView()
            case .available(let remaining):
                banner(
                    title: availableTitle(remaining: remaining),
                    detail: availableDetail,
                    exhausted: false
                )
            case .approaching(let remaining):
                banner(
                    title: approachingTitle(remaining: remaining),
                    detail: approachingDetail,
                    exhausted: false
                )
            case .exhausted:
                banner(
                    title: exhaustedTitle,
                    detail: exhaustedDetail,
                    exhausted: true
                )
            }
        }
    }

    private func banner(title: String, detail: String, exhausted: Bool) -> some View {
        Button(action: onUpgrade) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.app(size: AppType.headline, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)

                    Text(detail)
                        .font(.app(size: AppType.subhead, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Text(exhausted ? "Upgrade" : "Plus")
                    .font(.app(size: AppType.subhead, weight: .bold))
                    .foregroundStyle(exhausted ? AppTheme.onAccent : AppTheme.accent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        exhausted ? AppTheme.accent : AppTheme.accentSoft,
                        in: Capsule()
                    )
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(
                exhausted ? AppTheme.caution.opacity(0.12) : AppTheme.accentSoft,
                in: RoundedRectangle(cornerRadius: AppLayout.radius, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: AppLayout.radius, style: .continuous)
                    .strokeBorder(
                        (exhausted ? AppTheme.caution : AppTheme.accent).opacity(0.28),
                        lineWidth: 1
                    )
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(detail)
        .accessibilityHint("Opens Pock Plus upgrade")
    }

    private func availableTitle(remaining: Int) -> String {
        if limit.isMonthly {
            return "\(remaining) free left this month"
        }
        return "\(remaining) free \(remaining == 1 ? limit.unitSingular : limit.unitPlural) left"
    }

    private var availableDetail: String {
        if limit.isMonthly {
            return "Then Plus unlocks unlimited scans."
        }
        return "Plus removes the free \(limit.unitSingular) limit."
    }

    private func approachingTitle(remaining: Int) -> String {
        if limit.isMonthly {
            return "\(remaining) free left this month"
        }
        return "\(remaining) free \(limit.unitSingular) left"
    }

    private var approachingDetail: String {
        "Upgrade to Plus for unlimited \(limit.unitPlural)."
    }

    private var exhaustedTitle: String {
        if limit.isMonthly {
            return "Free scans used up"
        }
        return "Free \(limit.unitPlural) used up"
    }

    private var exhaustedDetail: String {
        if limit.isMonthly {
            return "Upgrade to Plus for unlimited receipt scans."
        }
        return "Upgrade to Plus for unlimited \(limit.unitPlural)."
    }
}
