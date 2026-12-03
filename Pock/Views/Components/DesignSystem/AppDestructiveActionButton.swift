//
//  AppDestructiveActionButton.swift
//  Pock
//

import SwiftUI

/// Full-width destructive action anchored at the bottom of detail pages.
struct AppDestructiveActionButton: View {
    var title: String
    var icon: AppIconName = .trash
    var isEnabled: Bool = true
    var action: () -> Void

    init(
        _ title: String,
        icon: AppIconName = .trash,
        isEnabled: Bool = true,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.icon = icon
        self.isEnabled = isEnabled
        self.action = action
    }

    var body: some View {
        AppDetailActionButton(
            title,
            icon: icon,
            style: .destructive,
            isEnabled: isEnabled,
            action: action
        )
        .padding(.top, AppLayout.stack)
    }
}
