//
//  AppSectionHeader.swift
//  Pock
//

import SwiftUI

/// Page section title with optional trailing action (See all, link, etc.).
struct AppSectionHeader<Trailing: View>: View {
    let title: LocalizedStringKey
    var spacing: CGFloat = AppLayout.rowIconSpacing
    @ViewBuilder var trailing: () -> Trailing

    init(
        _ title: LocalizedStringKey,
        spacing: CGFloat = AppLayout.rowIconSpacing,
        @ViewBuilder trailing: @escaping () -> Trailing
    ) {
        self.title = title
        self.spacing = spacing
        self.trailing = trailing
    }

    var body: some View {
        HStack(spacing: spacing) {
            Text(title)
                .font(.app(size: AppType.title, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)

            Spacer(minLength: 8)

            trailing()
        }
    }
}

extension AppSectionHeader where Trailing == EmptyView {
    init(_ title: LocalizedStringKey) {
        self.init(title) { EmptyView() }
    }
}

/// Accent “See all” label for section headers.
struct AppSeeAllLabel: View {
    var title: LocalizedStringKey = "See all"

    var body: some View {
        Text(title)
            .font(.app(size: AppType.footnote, weight: .semibold))
            .foregroundStyle(AppTheme.accent)
    }
}
