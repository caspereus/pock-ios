//
//  AppChartStyle.swift
//  Pock
//

import Charts
import SwiftUI

/// Shared visual tokens for Pock charts — one answer per chart, minimal chrome.
enum AppChartStyle {
    static let height: CGFloat = 160
    static let barPlotHeight: CGFloat = 150
    static let lineWidth: CGFloat = 2.5
    static let projectedLineWidth: CGFloat = 2
    static let selectionRuleWidth: CGFloat = 1
    static let selectionOuterSize: CGFloat = 96
    static let selectionInnerSize: CGFloat = 36
    static let gridLineWidth: CGFloat = 0.5
    static let barTopRadius: CGFloat = 4
    static let barBottomRadius: CGFloat = 1
    static let barMaxWidth: CGFloat = 26
    static let plotInsetRadius: CGFloat = 14
    static let legendSwatch: CGFloat = 12
    static let projectedDash: [CGFloat] = [5, 4]

    static func areaFill(for color: Color) -> LinearGradient {
        LinearGradient(
            colors: [color.opacity(0.28), color.opacity(0.03)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    static func barFill(isPrimary: Bool) -> AnyShapeStyle {
        if isPrimary {
            AnyShapeStyle(
                LinearGradient(
                    colors: [AppTheme.chartCurrent, AppTheme.chartCurrent.opacity(0.55)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
        } else {
            AnyShapeStyle(AppTheme.chartPrevious)
        }
    }

    static func paddedYDomain(
        values: [Double],
        baselineZero: Bool = false,
        padFraction: Double = 0.14
    ) -> ClosedRange<Double> {
        let minValue = values.min() ?? 0
        let maxValue = values.max() ?? 0
        let lower = baselineZero ? 0 : minValue
        let span = maxValue - lower
        let pad = span < 1
            ? max(abs(maxValue) * 0.06, 1)
            : max(span * padFraction, abs(maxValue) * 0.01)
        let top = max(maxValue + pad, baselineZero ? 1 : maxValue + pad)
        return lower...(baselineZero ? max(top, 1) : top)
    }
}

/// Date + value sample used by time-series charts.
struct AppChartPoint: Identifiable, Equatable {
    let date: Date
    let value: Double

    var id: Date { date }
}

/// Diagonal hatch for secondary / comparison series (bars, swatches).
struct DiagonalHatch: View {
    var color: Color = AppTheme.chartHatch
    var spacing: CGFloat = 4.5

    var body: some View {
        Canvas { context, size in
            var x = -size.height
            while x < size.width + size.height {
                var path = Path()
                path.move(to: CGPoint(x: x, y: size.height))
                path.addLine(to: CGPoint(x: x + size.height, y: 0))
                context.stroke(path, with: .color(color), lineWidth: 1.2)
                x += spacing
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Compact legend row for chart series.
struct AppChartLegendItem: View {
    enum Swatch {
        case line(Color)
        case bar(isCurrent: Bool)
        case color(Color)
    }

    private let titleKey: LocalizedStringKey?
    private let titleText: String?
    let swatch: Swatch

    init(title: LocalizedStringKey, swatch: Swatch) {
        self.titleKey = title
        self.titleText = nil
        self.swatch = swatch
    }

    init(title: String, swatch: Swatch) {
        self.titleKey = nil
        self.titleText = title
        self.swatch = swatch
    }

    var body: some View {
        HStack(spacing: 6) {
            swatchView
            Group {
                if let titleKey {
                    Text(titleKey)
                } else if let titleText {
                    Text(titleText)
                }
            }
            .font(.app(size: AppType.caption, weight: .medium))
            .foregroundStyle(AppTheme.textSecondary)
            .lineLimit(2)
            .minimumScaleFactor(0.8)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var swatchView: some View {
        switch swatch {
        case .line(let color):
            Capsule()
                .fill(color)
                .frame(width: 16, height: 3)
        case .bar(let isCurrent):
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(isCurrent ? AppTheme.chartCurrent : AppTheme.chartPrevious)
                .overlay {
                    if !isCurrent {
                        DiagonalHatch(spacing: 3)
                            .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                    }
                }
                .frame(width: AppChartStyle.legendSwatch, height: AppChartStyle.legendSwatch)
        case .color(let color):
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(color)
                .frame(width: AppChartStyle.legendSwatch, height: AppChartStyle.legendSwatch)
        }
    }
}
