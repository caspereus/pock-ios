//
//  AppearanceSettingsView.swift
//  Pock
//

import SwiftUI

struct AppearanceSettingsView: View {
    @Environment(TransactionStore.self) private var store
    @Environment(\.proStore) private var proStore

    @State private var showUpgrade = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                appearanceSection
                proBackgroundSection
            }
            .padding(.horizontal, AppLayout.screen)
            .padding(.top, AppLayout.screenTop)
            .padding(.bottom, AppLayout.screenBottom)
            .appReadableWidth()
        }
        .background(AppTheme.background.ignoresSafeArea())
        .navigationTitle("Appearance")
        .navigationBarTitleDisplayMode(.inline)
        .hidesSystemTabBar()
        .upgradeProSheet($showUpgrade)
        .sensoryFeedback(.selection, trigger: store.appearance)
        .sensoryFeedback(.selection, trigger: proStore.headerStyle)
    }

    private var appearanceSection: some View {
        HStack(spacing: 8) {
            ForEach(AppAppearance.allCases) { option in
                appearanceOption(option)
            }
        }
    }

    private var proBackgroundSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Plus background")
                .font(.app(size: AppType.footnote, weight: .semibold))
                .foregroundStyle(AppTheme.textSecondary)
                .padding(.horizontal, 4)

            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3),
                spacing: 10
            ) {
                ForEach(ProHeaderStyle.allCases) { style in
                    proBackgroundOption(style)
                }
            }
        }
    }

    private func appearanceOption(_ option: AppAppearance) -> some View {
        let selected = store.appearance == option

        return Button {
            withAnimation(.easeInOut(duration: 0.2)) {
                store.updateAppearance(option)
            }
        } label: {
            VStack(spacing: 10) {
                Image(option.imageName)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 22, height: 22)

                Text(option.title)
                    .font(.app(size: AppType.subhead, weight: .semibold))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .foregroundStyle(selected ? AppTheme.accent : AppTheme.textPrimary)
            .background(
                selected ? AppTheme.accentSoft : AppTheme.surface,
                in: RoundedRectangle(cornerRadius: AppLayout.radius, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: AppLayout.radius, style: .continuous)
                    .strokeBorder(selected ? AppTheme.accent : Color.clear, lineWidth: 1.5)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityLabel(option.title)
    }

    private func proBackgroundOption(_ style: ProHeaderStyle) -> some View {
        let selected = proStore.headerStyle == style
        let locked = !proStore.isPro && !style.isFree

        return Button {
            guard !locked else {
                showUpgrade = true
                return
            }
            withAnimation(.snappy(duration: 0.24)) {
                proStore.setHeaderStyle(style)
            }
        } label: {
            VStack(spacing: 8) {
                style.backdrop
                    .frame(height: 64)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(
                                selected ? style.glow : Color.white.opacity(0.22),
                                lineWidth: selected ? 2 : 1
                            )
                    }
                    .overlay {
                        if selected {
                            AppIcon(.check)
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(.white)
                        } else if locked {
                            BrandPlusMark(color: .white, size: 11)
                                .padding(6)
                                .background(.black.opacity(0.28), in: Circle())
                        }
                    }
                    .shadow(
                        color: selected ? style.glow.opacity(0.35) : .clear,
                        radius: 8,
                        y: 2
                    )

                Text(style.title)
                    .font(.app(size: 10, weight: .semibold))
                    .foregroundStyle(selected ? style.top : AppTheme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .opacity(locked ? 0.72 : 1)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityLabel(style.title)
        .accessibilityHint(locked ? "Opens Pock Plus upgrade" : "Sets the Home header background")
    }
}

#Preview {
    NavigationStack {
        AppearanceSettingsView()
    }
    .environment(TransactionStore())
    .preferredColorScheme(.dark)
}
