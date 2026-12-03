//
//  AppDetailActionButton.swift
//  Pock
//

import SwiftUI

enum AppDetailActionStyle {
    case primary
    case secondary
    case destructive
}

/// Capsule action used on detail pages (transfer, add, pause, delete).
struct AppDetailActionButton: View {
    var title: String
    var icon: AppIconName?
    var style: AppDetailActionStyle = .secondary
    var isEnabled: Bool = true
    var action: () -> Void

    init(
        _ title: String,
        icon: AppIconName? = nil,
        style: AppDetailActionStyle = .secondary,
        isEnabled: Bool = true,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.icon = icon
        self.style = style
        self.isEnabled = isEnabled
        self.action = action
    }

    var body: some View {
        Button(role: style == .destructive ? .destructive : nil, action: action) {
            Group {
                if let icon {
                    Label {
                        Text(LocalizedStringKey(title))
                    } icon: {
                        AppIcon(icon, size: 16)
                    }
                } else {
                    Text(LocalizedStringKey(title))
                }
            }
            .font(.app(size: AppType.headline, weight: .semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .frame(minHeight: 44)
            .foregroundStyle(foreground)
            .background(background, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.45)
        .accessibilityAddTraits(.isButton)
    }

    private var foreground: Color {
        switch style {
        case .primary: AppTheme.onAccent
        case .secondary: AppTheme.textPrimary
        case .destructive: AppTheme.expense
        }
    }

    private var background: Color {
        switch style {
        case .primary: AppTheme.accent
        case .secondary: AppTheme.inputSurface
        case .destructive: AppTheme.expenseSoft
        }
    }
}
