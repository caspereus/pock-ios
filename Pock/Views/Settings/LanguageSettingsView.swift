//
//  LanguageSettingsView.swift
//  Pock
//

import SwiftUI

struct LanguageSettingsView: View {
    @Environment(TransactionStore.self) private var store

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                AppGrouped {
                    ForEach(AppLanguage.allCases) { language in
                        Button {
                            store.updateLanguage(language)
                        } label: {
                            row(language)
                        }
                        .buttonStyle(.plain)
                        .appRowSeparator(
                            visible: !AppLanguage.allCases.isLast(language),
                            inset: 56
                        )
                    }
                }
            }
            .padding(.horizontal, AppLayout.screen)
            .padding(.top, AppLayout.screenTop)
            .padding(.bottom, AppLayout.screenBottom)
            .appReadableWidth()
        }
        .background(AppTheme.background.ignoresSafeArea())
        .navigationTitle("Language")
        .navigationBarTitleDisplayMode(.inline)
        .hidesSystemTabBar()
        .sensoryFeedback(.selection, trigger: store.language)
    }

    private func row(_ language: AppLanguage) -> some View {
        let selected = store.language == language

        return HStack(spacing: AppLayout.rowIconSpacing) {
            Image(language.imageName)
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: 22, height: 22)
                .foregroundStyle(selected ? AppTheme.accent : AppTheme.textPrimary)
                .frame(width: 28, height: 28)

            Text(language.title)
                .font(.app(size: AppType.title, weight: .medium))
                .foregroundStyle(AppTheme.textPrimary)

            Spacer(minLength: 8)

            if selected {
                AppIcon(.check)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(AppTheme.accent)
            }
        }
        .padding(.vertical, 14)
        .padding(.horizontal, AppLayout.rowH)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityLabel(language.title)
        .accessibilityValue(language.detail)
    }
}

private extension AppLanguage {
    var imageName: String {
        switch self {
        case .system: "settings-lang-system"
        case .english: "settings-lang-english"
        case .indonesian: "settings-lang-indonesian"
        }
    }
}

#Preview {
    NavigationStack {
        LanguageSettingsView()
    }
    .environment(TransactionStore())
    .preferredColorScheme(.light)
}
