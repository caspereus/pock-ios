//
//  AppChartPeriodPicker.swift
//  Pock
//

import SwiftUI

/// Segmented control for chart time ranges (1W / 1M / 1Y…).
struct AppChartPeriodPicker<Period: Hashable & Identifiable>: View {
    let periods: [Period]
    @Binding var selection: Period
    let title: (Period) -> String
    var accessibilityTitle: ((Period) -> String)?
    var tint: Color = AppTheme.accent

    var body: some View {
        AppSegmentedPicker(
            options: periods,
            selection: $selection,
            title: title,
            accessibilityTitle: accessibilityTitle,
            tint: tint,
            label: "Chart period"
        )
    }
}
