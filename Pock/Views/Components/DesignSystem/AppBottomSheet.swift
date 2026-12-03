//
//  AppBottomSheet.swift
//  Pock
//

import SwiftUI

// MARK: - Form / picker shell

/// Navigation bottom sheet with inline title, close control, and shared presentation.
///
/// Use for selectors and short forms. Content owns its own padding
/// (typically `.sheetContentPadding()` or `SheetLayout` insets).
struct AppBottomSheet<Content: View>: View {
    let title: String
    var style: AppSheetStyle = .picker
    var showsCloseButton: Bool = true
    @ViewBuilder var content: () -> Content

    @Environment(\.dismiss) private var dismiss

    init(
        title: String,
        style: AppSheetStyle = .picker,
        showsCloseButton: Bool = true,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.style = style
        self.showsCloseButton = showsCloseButton
        self.content = content
    }

    var body: some View {
        NavigationStack {
            content()
                .modifier(AppSheetChromeModifier(
                    title: title,
                    showsCloseButton: showsCloseButton,
                    onClose: { dismiss() }
                ))
        }
        .sheetPresentation(style)
    }
}

private struct AppSheetChromeModifier: ViewModifier {
    let title: String
    let showsCloseButton: Bool
    let onClose: () -> Void

    func body(content: Content) -> some View {
        let titled = content.sheetNavigationTitle(title)
        if showsCloseButton {
            titled.sheetCloseButton(onClose)
        } else {
            titled
        }
    }
}

// MARK: - Confirm / message pieces

/// Centered title + optional supporting message for compact confirm sheets.
struct AppSheetMessage: View {
    var title: LocalizedStringKey
    var message: LocalizedStringKey?
    var titleFontSize: CGFloat = AppType.display
    var messageFontSize: CGFloat = AppType.headline

    init(
        _ title: LocalizedStringKey,
        message: LocalizedStringKey? = nil,
        titleFontSize: CGFloat = AppType.display,
        messageFontSize: CGFloat = AppType.headline
    ) {
        self.title = title
        self.message = message
        self.titleFontSize = titleFontSize
        self.messageFontSize = messageFontSize
    }

    var body: some View {
        VStack(spacing: 8) {
            Text(title)
                .font(.app(size: titleFontSize, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)
                .multilineTextAlignment(.center)

            if let message {
                Text(message)
                    .font(.app(size: messageFontSize, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// Vertical stack for sheet CTAs (primary above secondary).
struct AppSheetActionStack<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: SheetLayout.actionSpacing) {
            content()
        }
    }
}

/// Full-width capsule primary action used in confirm / intro sheets.
struct AppSheetPrimaryButton: View {
    var title: LocalizedStringKey
    var tint: Color = AppTheme.accent
    var role: ButtonRole? = nil
    var isEnabled: Bool = true
    var action: () -> Void

    init(
        _ title: LocalizedStringKey,
        tint: Color = AppTheme.accent,
        role: ButtonRole? = nil,
        isEnabled: Bool = true,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.tint = tint
        self.role = role
        self.isEnabled = isEnabled
        self.action = action
    }

    var body: some View {
        Button(role: role, action: action) {
            Text(title)
                .font(.app(size: AppType.title, weight: .semibold))
                .foregroundStyle(isEnabled ? AppTheme.onAccent : AppTheme.textSecondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, SheetLayout.primaryButtonVertical)
                .background(isEnabled ? tint : AppTheme.inset, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityLabel(title)
    }
}

/// Text-style secondary / cancel action under a primary sheet button.
struct AppSheetSecondaryButton: View {
    var title: LocalizedStringKey
    var tint: Color = AppTheme.textSecondary
    var role: ButtonRole? = .cancel
    var isEnabled: Bool = true
    var action: () -> Void

    init(
        _ title: LocalizedStringKey,
        tint: Color = AppTheme.textSecondary,
        role: ButtonRole? = .cancel,
        isEnabled: Bool = true,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.tint = tint
        self.role = role
        self.isEnabled = isEnabled
        self.action = action
    }

    var body: some View {
        Button(role: role, action: action) {
            Text(title)
                .font(.app(size: AppType.title, weight: .medium))
                .foregroundStyle(tint)
                .frame(maxWidth: .infinity)
                .padding(.vertical, SheetLayout.secondaryButtonVertical)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
    }
}

/// Content-height confirm sheet: message/header above a stacked action column.
struct AppFitSheet<Header: View, Actions: View>: View {
    var topPadding: CGFloat = SheetLayout.confirmTop
    var initialHeight: CGFloat = 320
    /// When false, renders only the confirm body — use with `fitConfirmSheet` overlays.
    var usesSystemPresentation: Bool = true
    @ViewBuilder var header: () -> Header
    @ViewBuilder var actions: () -> Actions

    var body: some View {
        let stack = VStack(spacing: 0) {
            header()
                .padding(.bottom, SheetLayout.confirmHeaderBottom)

            AppSheetActionStack {
                actions()
            }
        }
        .padding(.top, topPadding)
        .sheetContentPadding()

        if usesSystemPresentation {
            stack.sheetFitContent(initialHeight: initialHeight)
        } else {
            stack
        }
    }
}

#Preview("Picker shell") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            AppBottomSheet(title: "Category", style: .compactPicker) {
                Text("Options")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .sheetContentPadding()
            }
        }
        .preferredColorScheme(.light)
}

#Preview("Fit confirm") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            AppFitSheet {
                AppSheetMessage(
                    "Delete this transaction?",
                    message: "Lunch · Rp 50.000"
                )
            } actions: {
                AppSheetPrimaryButton("Delete", tint: AppTheme.expense, role: .destructive) {}
                AppSheetSecondaryButton("Cancel") {}
            }
        }
        .preferredColorScheme(.light)
}
