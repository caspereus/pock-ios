//
//  AppBarChart.swift
//  Pock
//

import SwiftUI

struct AppBarBucket: Identifiable {
    let start: Date
    let end: Date
    let amount: Double
    let isPrimary: Bool
    let isCurrent: Bool
    let label: String

    var id: Date { start }
}

/// Custom bar chart for weekly / daily insight cards (not Swift Charts).
struct AppBarChart: View {
    let buckets: [AppBarBucket]
    let axisLabel: (Double) -> String
    var primaryAccessibilityValue: String = "Selected"
    var secondaryAccessibilityValue: String?
    var plotHeight: CGFloat = AppChartStyle.barPlotHeight

    private let axisWidth: CGFloat = 46

    private var axisMax: Double {
        let peak = buckets.map(\.amount).max() ?? 0
        guard peak > 0 else { return 3 }
        return niceStep(peak / 3) * 3
    }

    private func niceStep(_ value: Double) -> Double {
        let magnitude = pow(10, floor(log10(value)))
        let residual = value / magnitude
        let step: Double = switch residual {
        case ...1: 1
        case ...1.5: 1.5
        case ...2: 2
        case ...2.5: 2.5
        case ...3: 3
        case ...4: 4
        case ...5: 5
        case ...6: 6
        case ...8: 8
        default: 10
        }
        return step * magnitude
    }

    private var ticks: [Double] {
        [axisMax, axisMax * 2 / 3, axisMax / 3, 0]
    }

    private var barSpacing: CGFloat {
        buckets.count > 7 ? 4 : 6
    }

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                gridLines
                yAxisLabels

                HStack(alignment: .bottom, spacing: barSpacing) {
                    ForEach(buckets) { bucket in
                        bar(bucket)
                    }
                }
                .padding(.trailing, axisWidth)
            }
            .frame(height: plotHeight)

            HStack(spacing: barSpacing) {
                ForEach(buckets) { bucket in
                    Text(bucket.label)
                        .font(.app(size: 10, weight: bucket.isCurrent ? .semibold : .medium))
                        .foregroundStyle(bucket.isCurrent ? AppTheme.textPrimary : AppTheme.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                        .frame(maxWidth: .infinity)
                        .overlay(alignment: .bottom) {
                            if bucket.isCurrent {
                                Capsule()
                                    .fill(AppTheme.textPrimary)
                                    .frame(width: 20, height: 2)
                                    .offset(y: 5)
                            }
                        }
                }
            }
            .padding(.trailing, axisWidth)
            .padding(.bottom, 4)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 10)
        .background(
            AppTheme.inset,
            in: RoundedRectangle(cornerRadius: AppChartStyle.plotInsetRadius, style: .continuous)
        )
    }

    private var gridLines: some View {
        GeometryReader { geo in
            ForEach(Array(ticks.indices), id: \.self) { index in
                Rectangle()
                    .fill(AppTheme.gridLine)
                    .frame(height: 1)
                    .position(
                        x: geo.size.width / 2,
                        y: geo.size.height * CGFloat(index) / CGFloat(ticks.count - 1)
                    )
            }
        }
    }

    private var yAxisLabels: some View {
        GeometryReader { geo in
            ForEach(Array(ticks.enumerated()), id: \.offset) { index, value in
                Text(axisLabel(value))
                    .font(.app(size: 10, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .frame(width: axisWidth - 6, alignment: .trailing)
                    .position(
                        x: geo.size.width - (axisWidth - 6) / 2,
                        y: geo.size.height * CGFloat(index) / CGFloat(ticks.count - 1)
                    )
            }
        }
        .accessibilityHidden(true)
    }

    private func bar(_ bucket: AppBarBucket) -> some View {
        let ratio = axisMax > 0 ? min(bucket.amount / axisMax, 1) : 0
        let height = bucket.amount > 0 ? max(plotHeight * ratio, 5) : 0
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: AppChartStyle.barTopRadius,
            bottomLeadingRadius: AppChartStyle.barBottomRadius,
            bottomTrailingRadius: AppChartStyle.barBottomRadius,
            topTrailingRadius: AppChartStyle.barTopRadius,
            style: .continuous
        )

        return shape
            .fill(AppChartStyle.barFill(isPrimary: bucket.isPrimary))
            .overlay {
                if !bucket.isPrimary {
                    DiagonalHatch()
                        .clipShape(shape)
                }
            }
            .frame(height: height)
            .frame(maxWidth: AppChartStyle.barMaxWidth)
            .frame(maxWidth: .infinity, alignment: .bottom)
            .accessibilityLabel(bucket.label)
            .accessibilityValue(
                bucket.isPrimary
                    ? primaryAccessibilityValue
                    : (secondaryAccessibilityValue ?? primaryAccessibilityValue)
            )
    }
}
