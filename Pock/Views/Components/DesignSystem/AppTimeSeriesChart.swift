//
//  AppTimeSeriesChart.swift
//  Pock
//

import Charts
import SwiftUI

/// Scrubbable line / area chart used across Net Worth, category history, and forecasts.
struct AppTimeSeriesChart: View {
    let points: [AppChartPoint]
    let lineColor: Color
    var selectedDate: Date?
    var showsArea: Bool = true
    var showsEndpoint: Bool = true
    var interpolation: InterpolationMethod = .linear
    var height: CGFloat = AppChartStyle.height
    var xDomain: ClosedRange<Date>?
    var yDomain: ClosedRange<Double>?
    var axisDates: [Date] = []
    var axisLabel: (Date) -> String = {
        $0.formatted(.dateTime.month(.abbreviated).day())
    }
    var onSelect: ((Date?) -> Void)?

    private var calendar: Calendar { .current }

    private var resolvedXDomain: ClosedRange<Date> {
        if let xDomain { return xDomain }
        let start = points.first?.date ?? .now
        let end = points.last?.date ?? start
        guard end > start else {
            return start...start.addingTimeInterval(86_400)
        }
        return start...end
    }

    private var resolvedYDomain: ClosedRange<Double> {
        if let yDomain { return yDomain }
        return AppChartStyle.paddedYDomain(values: points.map(\.value))
    }

    private var displayedPoint: AppChartPoint? {
        guard !points.isEmpty else { return nil }
        if let selectedDate {
            return nearestPoint(to: selectedDate)
        }
        return points.last
    }

    var body: some View {
        Chart {
            ForEach(points) { point in
                if showsArea {
                    AreaMark(
                        x: .value("Date", point.date),
                        yStart: .value("Baseline", resolvedYDomain.lowerBound),
                        yEnd: .value("Value", point.value)
                    )
                    .foregroundStyle(AppChartStyle.areaFill(for: lineColor))
                    .interpolationMethod(interpolation)
                }

                LineMark(
                    x: .value("Date", point.date),
                    y: .value("Value", point.value)
                )
                .foregroundStyle(lineColor)
                .lineStyle(
                    StrokeStyle(
                        lineWidth: AppChartStyle.lineWidth,
                        lineCap: .round,
                        lineJoin: .round
                    )
                )
                .interpolationMethod(interpolation)
            }

            if let selected = displayedPoint, selectedDate != nil {
                selectionMarks(for: selected)
            } else if showsEndpoint, let last = points.last, selectedDate == nil {
                endpointMarks(for: last)
            }
        }
        .chartXScale(domain: resolvedXDomain)
        .chartYScale(domain: resolvedYDomain)
        .chartLegend(.hidden)
        .chartYAxis(.hidden)
        .chartXAxis {
            AxisMarks(values: axisDates) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: AppChartStyle.gridLineWidth))
                    .foregroundStyle(AppTheme.gridLine)
                AxisValueLabel {
                    if let date = value.as(Date.self) {
                        Text(axisLabel(date))
                            .font(.app(size: AppType.caption, weight: .medium))
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                }
            }
        }
        .chartOverlay { proxy in
            if onSelect != nil {
                GeometryReader { geo in
                    Rectangle()
                        .fill(.clear)
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in
                                    select(at: value.location, proxy: proxy, geometry: geo)
                                }
                                .onEnded { _ in
                                    onSelect?(nil)
                                }
                        )
                }
            }
        }
        .frame(height: height)
        .transaction { $0.animation = nil }
        .sensoryFeedback(
            .selection,
            trigger: selectedDate.map { calendar.startOfDay(for: $0) }
        )
        .accessibilityHidden(true)
    }

    @ChartContentBuilder
    private func selectionMarks(for point: AppChartPoint) -> some ChartContent {
        RuleMark(x: .value("Selected", point.date))
            .foregroundStyle(AppTheme.divider)
            .lineStyle(StrokeStyle(lineWidth: AppChartStyle.selectionRuleWidth))

        PointMark(
            x: .value("Selected", point.date),
            y: .value("Value", point.value)
        )
        .foregroundStyle(lineColor)
        .symbolSize(AppChartStyle.selectionOuterSize)

        PointMark(
            x: .value("Selected", point.date),
            y: .value("Value", point.value)
        )
        .foregroundStyle(Color.white)
        .symbolSize(AppChartStyle.selectionInnerSize)
    }

    @ChartContentBuilder
    private func endpointMarks(for point: AppChartPoint) -> some ChartContent {
        PointMark(
            x: .value("Date", point.date),
            y: .value("Value", point.value)
        )
        .foregroundStyle(lineColor)
        .symbolSize(AppChartStyle.selectionOuterSize)

        PointMark(
            x: .value("Date", point.date),
            y: .value("Value", point.value)
        )
        .foregroundStyle(Color.white)
        .symbolSize(AppChartStyle.selectionInnerSize)
    }

    private func nearestPoint(to date: Date) -> AppChartPoint? {
        let day = calendar.startOfDay(for: date)
        var low = 0
        var high = points.count - 1
        var best: AppChartPoint?
        while low <= high {
            let mid = (low + high) / 2
            let point = points[mid]
            if point.date <= day {
                best = point
                low = mid + 1
            } else {
                high = mid - 1
            }
        }
        return best ?? points.first
    }

    private func select(at location: CGPoint, proxy: ChartProxy, geometry: GeometryProxy) {
        guard let plotFrame = proxy.plotFrame else { return }
        let origin = geometry[plotFrame].origin
        let x = location.x - origin.x
        guard let date: Date = proxy.value(atX: x) else { return }
        onSelect?(date)
    }
}
