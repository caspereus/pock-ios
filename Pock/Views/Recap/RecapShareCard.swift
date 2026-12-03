//
//  RecapShareCard.swift
//  Pock
//

import SwiftUI

/// Dedicated 9:16 share renderer — not a UI screenshot.
struct RecapShareCard: View {
    static let designSize = CGSize(width: 1080, height: 1920)

    let data: MonthlyRecapData
    var theme: ShareStoryTheme = .aurora
    var hideAmounts = false

    private var chrome: ShareStoryChrome {
        ShareStoryChrome(theme: theme, hasPhoto: false)
    }

    var body: some View {
        ZStack {
            RecapBackgroundScene(slideType: .finale, reduceMotion: true)
                .frame(width: Self.designSize.width, height: Self.designSize.height)

            VStack(spacing: 0) {
                Spacer(minLength: 120)

                HStack(spacing: 18) {
                    BrandLogo(style: .share, color: chrome.ink)

                    Text(data.monthName)
                        .font(.app(size: 30, weight: .semibold))
                        .foregroundStyle(chrome.muted)
                }
                .frame(maxWidth: .infinity)

                Text(L10n.string("My \(data.monthName)"))
                    .font(.app(size: 64, weight: .bold))
                    .foregroundStyle(chrome.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 64)

                VStack(spacing: 40) {
                    ForEach(data.highlights.prefix(5)) { item in
                        shareRow(item)
                    }
                }
                .frame(maxWidth: 760)
                .frame(maxWidth: .infinity)
                .padding(.top, 68)

                Spacer(minLength: 120)
            }
            .padding(.horizontal, 88)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: Self.designSize.width, height: Self.designSize.height)
        .clipped()
    }

    private func shareRow(_ item: MonthlyRecapHighlight) -> some View {
        VStack(spacing: 12) {
            AppIcon(icon(for: item.style), size: 34)
                .foregroundStyle(chrome.ink.opacity(0.9))
                .frame(width: 54, height: 54)
                .background(.white.opacity(0.13), in: Circle())

            Text(hideAmounts ? item.hiddenTitle : item.title)
                .font(.app(size: 42, weight: .bold))
                .foregroundStyle(chrome.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)

            if !hideAmounts, let subtitle = item.subtitle, item.style != .amount {
                Text(subtitle)
                    .font(.app(size: 30, weight: .medium))
                    .foregroundStyle(chrome.muted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func icon(for style: MonthlyRecapHighlight.Style) -> AppIconName {
        switch style {
        case .amount: .cash
        case .category: .star
        case .habit: .cup
        case .comparison: .trendingDown
        case .goals: .target
        }
    }
}
