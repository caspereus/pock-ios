//
//  AppMetricGroup.swift
//  Pock
//

import SwiftUI

/// Label / value metric row used in detail cards.
struct AppMetricRow<Accessory: View>: View {
    let title: String
    let value: String
    var valueColor: Color = AppTheme.textPrimary
    var verticalPadding: CGFloat = 12
    var showsChevron: Bool = false
    @ViewBuilder var accessory: () -> Accessory

    init(
        title: String,
        value: String,
        valueColor: Color = AppTheme.textPrimary,
        verticalPadding: CGFloat = 12,
        showsChevron: Bool = false,
        @ViewBuilder accessory: @escaping () -> Accessory
    ) {
        self.title = title
        self.value = value
        self.valueColor = valueColor
        self.verticalPadding = verticalPadding
        self.showsChevron = showsChevron
        self.accessory = accessory
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Text(title)
                .font(.app(size: AppType.caption, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)
            Spacer(minLength: 8)
            accessory()
            Text(value)
                .font(.app(size: AppType.amount, weight: .bold, design: .rounded))
                .foregroundStyle(valueColor)
                .multilineTextAlignment(.trailing)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .contentTransition(.numericText())
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary.opacity(0.45))
            }
        }
        .padding(.vertical, verticalPadding)
        .padding(.horizontal, 14)
        .contentShape(Rectangle())
    }
}

extension AppMetricRow where Accessory == EmptyView {
    init(
        title: String,
        value: String,
        valueColor: Color = AppTheme.textPrimary,
        verticalPadding: CGFloat = 12,
        showsChevron: Bool = false
    ) {
        self.init(
            title: title,
            value: value,
            valueColor: valueColor,
            verticalPadding: verticalPadding,
            showsChevron: showsChevron
        ) {
            EmptyView()
        }
    }
}

/// Outlined stack of metric rows with inset dividers between children.
struct AppMetricGroup<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            content()
        }
        .appGrouped()
    }
}

struct AppMetricDivider: View {
    var body: some View {
        Divider()
            .padding(.horizontal, 14)
    }
}
