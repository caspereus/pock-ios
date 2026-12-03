//
//  ShortcutsSettingsView.swift
//  Pock
//

import SwiftUI

struct ShortcutsSettingsView: View {
    @Environment(\.openURL) private var openURL

    private var siriItems: [ShortcutGuideItem] {
        let name = Brand.name
        return [
            ShortcutGuideItem(
                id: "expense",
                title: "Log expense",
                phrase: "Log an expense in \(name)",
                note: "Saves amount and category without opening the app.",
                imageName: "settings-shortcut-expense"
            ),
            ShortcutGuideItem(
                id: "balance",
                title: "Get balance",
                phrase: "What's my balance in \(name)",
                note: "Needs Face ID or your PIN if the app is locked.",
                imageName: "settings-shortcut-balance"
            ),
            ShortcutGuideItem(
                id: "scan",
                title: "Scan receipt",
                phrase: "Scan a receipt in \(name)",
                note: "Opens camera, photos, or a statement.",
                imageName: "settings-shortcut-scan"
            ),
        ]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Ask Siri")
                        .font(.app(size: AppType.footnote, weight: .semibold))
                        .foregroundStyle(AppTheme.textSecondary)
                        .padding(.horizontal, 4)

                    AppGrouped {
                        ForEach(siriItems) { item in
                            shortcutRow(item)
                                .appRowSeparator(visible: !siriItems.isLast(item), inset: 56)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("More in Shortcuts")
                        .font(.app(size: AppType.footnote, weight: .semibold))
                        .foregroundStyle(AppTheme.textSecondary)
                        .padding(.horizontal, 4)

                    AppGrouped {
                        row(
                            title: "Scan screenshot",
                            imageName: "settings-shortcut-screenshot"
                        )
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("Scan screenshot")
                        .accessibilityValue(
                            "In Shortcuts, add Take Screenshot, then Scan Screenshot in \(Brand.name)."
                        )
                        .appRowSeparator(visible: true, inset: 56)

                        Button {
                            if let url = URL(string: "shortcuts://") {
                                openURL(url)
                            }
                        } label: {
                            row(
                                title: "Open Shortcuts",
                                imageName: "settings-shortcut-open",
                                showsChevron: true
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, AppLayout.screen)
            .padding(.top, AppLayout.screenTop)
            .padding(.bottom, AppLayout.screenBottom)
            .appReadableWidth()
        }
        .background(AppTheme.background.ignoresSafeArea())
        .navigationTitle("Siri & Shortcuts")
        .navigationBarTitleDisplayMode(.inline)
        .hidesSystemTabBar()
    }

    private func shortcutRow(_ item: ShortcutGuideItem) -> some View {
        row(
            title: item.title,
            imageName: item.imageName
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel(item.title)
        .accessibilityValue("Say \(item.phrase). \(item.note)")
    }

    private func row(
        title: String,
        imageName: String,
        showsChevron: Bool = false
    ) -> some View {
        HStack(spacing: AppLayout.rowIconSpacing) {
            Image(imageName)
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: 22, height: 22)
                .foregroundStyle(AppTheme.textPrimary)
                .frame(width: AppLayout.compactIcon, height: AppLayout.compactIcon)

            Text(title)
                .font(.app(size: AppType.title, weight: .medium))
                .foregroundStyle(AppTheme.textPrimary)

            Spacer(minLength: 8)

            if showsChevron {
                AppIcon(.externalLink)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary.opacity(0.45))
            }
        }
        .padding(.vertical, 14)
        .padding(.horizontal, AppLayout.rowH)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}

private struct ShortcutGuideItem: Identifiable {
    let id: String
    let title: String
    let phrase: String
    let note: String
    let imageName: String
}

#Preview {
    NavigationStack {
        ShortcutsSettingsView()
    }
    .preferredColorScheme(.light)
}
