//
//  SettingsRow.swift
//  Pock
//

import SwiftUI

/// Standard settings list row with asset leading icon.
struct SettingsRow<Trailing: View>: View {
    let title: LocalizedStringKey
    var imageName: String
    var badge: String? = nil
    var destructive: Bool = false
    var showsChevron: Bool = true
    @ViewBuilder var trailing: () -> Trailing

    init(
        title: LocalizedStringKey,
        imageName: String,
        badge: String? = nil,
        destructive: Bool = false,
        showsChevron: Bool = true,
        @ViewBuilder trailing: @escaping () -> Trailing
    ) {
        self.title = title
        self.imageName = imageName
        self.badge = badge
        self.destructive = destructive
        self.showsChevron = showsChevron
        self.trailing = trailing
    }

    var body: some View {
        HStack(spacing: AppLayout.rowIconSpacing) {
            Image(imageName)
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: 24, height: 24)
                .foregroundStyle(tint)
                .frame(width: AppLayout.rowIcon, height: AppLayout.rowIcon)

            Text(title)
                .font(.app(size: AppType.title, weight: .medium, relativeTo: .body))
                .foregroundStyle(tint)

            Spacer(minLength: 8)

            if let badge {
                Text(badge)
                    .font(.app(size: AppType.subhead, weight: .semibold))
                    .foregroundStyle(AppTheme.accent)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(AppTheme.accentSoft, in: Capsule())
            }

            trailing()

            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary.opacity(0.45))
            }
        }
        .padding(.vertical, 14)
        .padding(.horizontal, AppLayout.rowH)
        .contentShape(Rectangle())
    }

    private var tint: Color {
        destructive ? AppTheme.expense : AppTheme.textPrimary
    }
}

extension SettingsRow where Trailing == EmptyView {
    init(
        title: LocalizedStringKey,
        imageName: String,
        badge: String? = nil,
        destructive: Bool = false,
        showsChevron: Bool = true
    ) {
        self.init(
            title: title,
            imageName: imageName,
            badge: badge,
            destructive: destructive,
            showsChevron: showsChevron
        ) {
            EmptyView()
        }
    }
}
