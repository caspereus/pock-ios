//
//  FullPageEmptyState.swift
//  Pock
//

import SwiftUI

struct FullPageEmptyState: View {
    enum Placement {
        /// Centers in the remaining screen — illustration when provided.
        case page
        /// Same stack, with room to sit under other scroll content — illustration when provided.
        case scroll
        /// Hugs its content inside a section — compact icon tile only.
        case section
    }

    let icon: AppIconName
    let illustration: EmptyStateIllustration?
    let title: String
    var subtitle: String?
    var actionTitle: String?
    var action: (() -> Void)?
    var secondaryTitle: String?
    var secondaryAction: (() -> Void)?
    var fillsBackground: Bool
    var placement: Placement

    init(
        icon: AppIconName? = nil,
        illustration: EmptyStateIllustration? = nil,
        title: String,
        subtitle: String? = nil,
        actionTitle: String? = nil,
        action: (() -> Void)? = nil,
        secondaryTitle: String? = nil,
        secondaryAction: (() -> Void)? = nil,
        fillsBackground: Bool = true,
        placement: Placement = .page
    ) {
        self.icon = icon ?? .tray
        self.illustration = illustration
        self.title = title
        self.subtitle = subtitle
        self.actionTitle = actionTitle
        self.action = action
        self.secondaryTitle = secondaryTitle
        self.secondaryAction = secondaryAction
        self.fillsBackground = fillsBackground
        self.placement = placement
    }

    private var showsIllustration: Bool {
        placement != .section && illustration != nil
    }

    var body: some View {
        VStack(spacing: 0) {
            if placement != .section {
                Spacer(minLength: topInset)
            }

            if showsIllustration, let illustration {
                illustrationView(illustration)
            } else {
                iconTile
            }

            VStack(spacing: 8) {
                Text(title)
                    .font(.app(size: AppType.title, weight: .bold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .multilineTextAlignment(.center)

                if let subtitle {
                    Text(subtitle)
                        .font(.app(size: showsIllustration ? AppType.headline : AppType.footnote, weight: showsIllustration ? .regular : .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                        .multilineTextAlignment(.center)
                        .lineSpacing(showsIllustration ? 3 : 0)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.top, showsIllustration ? 20 : 18)
            .padding(.horizontal, placement == .section ? 8 : 12)

            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.plain)
                    .font(.app(size: AppType.headline, weight: .semibold))
                    .foregroundStyle(showsIllustration ? AppTheme.onAccent : AppTheme.accent)
                    .padding(.horizontal, showsIllustration ? 18 : 0)
                    .padding(.vertical, showsIllustration ? 10 : 0)
                    .background {
                        if showsIllustration {
                            Capsule().fill(AppTheme.accent)
                        }
                    }
                    .padding(.top, showsIllustration ? 18 : 14)
            }

            if let secondaryTitle, let secondaryAction {
                Button(secondaryTitle, action: secondaryAction)
                    .buttonStyle(.plain)
                    .font(.app(size: AppType.footnote, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
                    .padding(.top, 12)
            }

            if placement != .section {
                Spacer(minLength: bottomInset)
            }
        }
        .padding(.vertical, placement == .section ? AppLayout.section : 0)
        .frame(maxWidth: .infinity, minHeight: placement == .scroll ? 380 : nil, maxHeight: placement == .page ? .infinity : nil)
        .appReadableWidth()
        .background {
            if fillsBackground {
                AppTheme.background.ignoresSafeArea()
            }
        }
    }

    private func illustrationView(_ kind: EmptyStateIllustration) -> some View {
        Image(kind.assetName)
            .resizable()
            .scaledToFit()
            .frame(maxWidth: 300)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .accessibilityHidden(true)
    }

    private var iconTile: some View {
        AppIcon(icon, size: 30)
            .foregroundStyle(AppTheme.textPrimary)
            .frame(width: AppLayout.emptyTile, height: AppLayout.emptyTile)
            .background {
                RoundedRectangle(cornerRadius: AppLayout.emptyTileRadius, style: .continuous)
                    .fill(AppTheme.inset)
                    .overlay {
                        RoundedRectangle(cornerRadius: AppLayout.emptyTileRadius, style: .continuous)
                            .strokeBorder(AppTheme.divider.opacity(0.7), lineWidth: 1)
                    }
            }
            .rotation3DEffect(
                .degrees(10),
                axis: (x: 0.82, y: -0.35, z: 0.12),
                perspective: 0.55
            )
            .accessibilityHidden(true)
    }

    private var topInset: CGFloat {
        switch placement {
        case .page: AppLayout.pageContentTop
        case .scroll: AppLayout.section
        case .section: 0
        }
    }

    private var bottomInset: CGFloat {
        switch placement {
        case .page: AppLayout.screenBottom
        case .scroll: AppLayout.pageContentTop
        case .section: 0
        }
    }
}

#Preview("Page") {
    NavigationStack {
        FullPageEmptyState(
            illustration: .transactions,
            title: "No transactions yet",
            actionTitle: "Add a transaction",
            action: {}
        )
        .navigationTitle("History")
        .navigationBarTitleDisplayMode(.inline)
    }
    .preferredColorScheme(.dark)
}

#Preview("Section") {
    VStack(alignment: .leading, spacing: 10) {
        AppSectionHeader("Recent")
        FullPageEmptyState(
            icon: .listDetails,
            title: "No transactions yet",
            actionTitle: "Add a transaction",
            action: {},
            fillsBackground: false,
            placement: .section
        )
    }
    .padding()
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    .background(AppTheme.background)
    .preferredColorScheme(.dark)
}
