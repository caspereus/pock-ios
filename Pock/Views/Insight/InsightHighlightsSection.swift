//
//  InsightHighlightsSection.swift
//  Pock
//

import SwiftUI

struct InsightHighlightsSection: View {
    @Environment(TransactionStore.self) private var store

    let highlights: [InsightHighlight]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            AppSectionHeader("Patterns")

            AppGrouped {
                ForEach(Array(highlights.enumerated()), id: \.element.id) { index, highlight in
                    highlightRow(highlight)
                        .appRowSeparator(visible: index < highlights.count - 1)
                }
            }
        }
    }

    private func highlightRow(_ highlight: InsightHighlight) -> some View {
        HStack(spacing: AppLayout.rowIconSpacing) {
            Image(highlight.imageName)
                .renderingMode(.original)
                .resizable()
                .scaledToFit()
                .frame(width: AppLayout.rowIcon, height: AppLayout.rowIcon)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(highlight.title)
                    .font(.app(size: AppType.headline, weight: .medium))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)

                Text(highlight.detail)
                    .font(.app(size: AppType.subhead, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            valueLabel(highlight.value)
                .font(.app(size: AppType.amount, weight: .bold, design: .rounded))
                .foregroundStyle(AppTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .contentTransition(.numericText())
                .privacySensitive()
        }
        .appRow()
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText(for: highlight))
    }

    @ViewBuilder
    private func valueLabel(_ value: InsightHighlight.Value) -> some View {
        switch value {
        case .amount(let amount):
            Text(store.display(amount))
        case .text(let text):
            Text(text)
        case .percent(let percent):
            Text("\(percent)%")
        case .count(let count):
            Text("\(count)×")
        }
    }

    private func accessibilityText(for highlight: InsightHighlight) -> String {
        let valueText: String
        switch highlight.value {
        case .amount(let amount):
            valueText = store.format(amount)
        case .text(let text):
            valueText = text
        case .percent(let percent):
            valueText = "\(percent)%"
        case .count(let count):
            valueText = L10n.string("\(count) times")
        }
        return "\(highlight.title), \(valueText), \(highlight.detail)"
    }
}
