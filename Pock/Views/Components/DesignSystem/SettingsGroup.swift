//
//  SettingsGroup.swift
//  Pock
//

import SwiftUI

/// Labeled grouped settings section (footnote title + `AppGrouped`).
struct SettingsGroup<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder var content: () -> Content

    init(_ title: LocalizedStringKey, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            AppGroupedSectionLabel(title)
            AppGrouped {
                content()
            }
        }
    }
}

/// Secondary uppercase-style label above a grouped list.
struct AppGroupedSectionLabel: View {
    private let title: Text

    init(_ title: LocalizedStringKey) {
        self.title = Text(title)
    }

    init(_ title: String) {
        self.title = Text(title)
    }

    var body: some View {
        title
            .font(.app(size: AppType.footnote, weight: .semibold))
            .foregroundStyle(AppTheme.textSecondary)
            .padding(.horizontal, 4)
    }
}
