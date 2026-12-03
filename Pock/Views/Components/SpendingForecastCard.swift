//
//  SpendingForecastCard.swift
//  Pock
//

import Charts
import SwiftUI

private struct ForecastDayPoint: Identifiable {
    let day: Int
    let total: Double

    var id: Int { day }
}

struct SpendingForecastCard: View {
    @Environment(TransactionStore.self) private var store

    let forecast: SpendingForecast?

    private var calendar: Calendar { store.language.calendar }
    private var now: Date { .now }

    private var monthInterval: DateInterval? {
        calendar.dateInterval(of: .month, for: now)
    }

    private var spending: [Transaction] {
        guard let monthInterval else { return [] }
        return SpendingForecastEngine.spendingToDate(
            transactions: store.transactions(in: monthInterval),
            now: now,
            calendar: calendar
        )
    }

    private var readiness: SpendingForecastReadiness? {
        SpendingForecastEngine.readiness(
            transactions: spending,
            now: now,
            calendar: calendar
        )
    }

    private var elapsedDays: Int { calendar.component(.day, from: now) }
    private var daysInMonth: Int {
        calendar.range(of: .day, in: .month, for: now)?.count ?? elapsedDays
    }

    private var spentAmount: Double {
        forecast?.spent ?? readiness?.spent ?? 0
    }

    private var dailyAverage: Double? {
        guard let forecast, forecast.elapsedDays > 0 else { return nil }
        return forecast.spent / Double(forecast.elapsedDays)
    }

    private var daysRemaining: Int { max(daysInMonth - elapsedDays, 0) }

    private var actualPoints: [ForecastDayPoint] {
        var byDay: [Int: Double] = [:]
        for item in spending {
            byDay[calendar.component(.day, from: item.date), default: 0] += item.amount
        }
        var running = 0.0
        return (1...max(elapsedDays, 1)).map { day in
            running += byDay[day, default: 0]
            return ForecastDayPoint(day: day, total: running)
        }
    }

    private var projectedPoints: [ForecastDayPoint] {
        guard let forecast else { return [] }
        let dailyPace = forecast.spent / Double(forecast.elapsedDays)
        return (forecast.elapsedDays...forecast.daysInMonth).map { day in
            ForecastDayPoint(
                day: day,
                total: forecast.spent + dailyPace * Double(day - forecast.elapsedDays)
            )
        }
    }

    private var daysLeftLabel: String {
        if daysRemaining == 1 {
            return L10n.string("1 day left")
        }
        return L10n.string("\(daysRemaining) days left")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            metrics
            pathChart

            if forecast == nil, let readiness {
                unlockHint(for: readiness)
            }
        }
        .padding(AppLayout.card)
        .appOutlined()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(accessibilityText)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("By month end")
                .font(.app(size: AppMoneyStyle.cardTitleSize, weight: AppMoneyStyle.cardTitleWeight))
                .foregroundStyle(AppTheme.textSecondary)

            if let forecast {
                AppMoneyText(
                    text: store.display(forecast.projectedTotal),
                    style: .card,
                    minimumScaleFactor: 0.6
                )
            } else {
                Text("Building your forecast")
                    .font(.app(size: AppType.title, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)
            }
        }
    }

    private var metrics: some View {
        HStack(alignment: .top, spacing: 0) {
            metricColumn(
                title: L10n.string("Spent"),
                value: store.display(spentAmount)
            )

            metricDivider

            metricColumn(
                title: L10n.string("Pace"),
                value: dailyAverage.map { "\(store.display($0))/day" } ?? "—"
            )

            metricDivider

            metricColumn(
                title: L10n.string("Days left"),
                value: "\(daysRemaining)"
            )
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 4)
        .background(AppTheme.inset, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(metricsAccessibility)
    }

    private func metricColumn(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.app(size: AppType.footnote, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)
            Text(value)
                .font(.app(size: AppType.amount, weight: .semibold, design: .rounded))
                .foregroundStyle(AppTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .contentTransition(.numericText())
                .privacySensitive()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
    }

    private var metricDivider: some View {
        Rectangle()
            .fill(AppTheme.divider)
            .frame(width: 1)
            .padding(.vertical, 2)
            .accessibilityHidden(true)
    }

    private var pathChart: some View {
        VStack(alignment: .leading, spacing: 12) {
            Chart {
                ForEach(actualPoints) { point in
                    AreaMark(
                        x: .value("Day", point.day),
                        yStart: .value("Baseline", 0),
                        yEnd: .value("Spent", point.total)
                    )
                    .foregroundStyle(AppChartStyle.areaFill(for: AppTheme.accent))
                    .interpolationMethod(.monotone)

                    LineMark(
                        x: .value("Day", point.day),
                        y: .value("Spent", point.total)
                    )
                    .foregroundStyle(AppTheme.accent)
                    .lineStyle(
                        StrokeStyle(
                            lineWidth: AppChartStyle.lineWidth,
                            lineCap: .round,
                            lineJoin: .round
                        )
                    )
                    .interpolationMethod(.monotone)
                }

                ForEach(projectedPoints) { point in
                    LineMark(
                        x: .value("Day", point.day),
                        y: .value("Projected", point.total)
                    )
                    .foregroundStyle(AppTheme.chartPrevious)
                    .lineStyle(
                        StrokeStyle(
                            lineWidth: AppChartStyle.projectedLineWidth,
                            dash: AppChartStyle.projectedDash
                        )
                    )
                    .interpolationMethod(.linear)
                }

                if let today = actualPoints.last {
                    RuleMark(x: .value("Today", today.day))
                        .foregroundStyle(AppTheme.divider)
                        .lineStyle(StrokeStyle(lineWidth: AppChartStyle.selectionRuleWidth))

                    PointMark(
                        x: .value("Day", today.day),
                        y: .value("Spent", today.total)
                    )
                    .foregroundStyle(AppTheme.accent)
                    .symbolSize(AppChartStyle.selectionOuterSize)

                    PointMark(
                        x: .value("Day", today.day),
                        y: .value("Spent", today.total)
                    )
                    .foregroundStyle(Color.white)
                    .symbolSize(AppChartStyle.selectionInnerSize)
                }
            }
            .chartXScale(domain: 1...max(daysInMonth, 2))
            .chartYScale(
                domain: AppChartStyle.paddedYDomain(
                    values: actualPoints.map(\.total) + projectedPoints.map(\.total),
                    baselineZero: true,
                    padFraction: 0.1
                )
            )
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .frame(height: AppChartStyle.height)
            .allowsHitTesting(false)
            .accessibilityLabel(
                forecast == nil
                    ? "Logged spending so far this month"
                    : "Cumulative spending and month-end forecast"
            )

            HStack(spacing: 18) {
                AppChartLegendItem(title: "Logged", swatch: .line(AppTheme.accent))
                if forecast != nil {
                    AppChartLegendItem(title: "Projected", swatch: .line(AppTheme.chartPrevious))
                }
            }
        }
    }

    private func unlockHint(for readiness: SpendingForecastReadiness) -> some View {
        HStack(alignment: .top, spacing: 10) {
            AppIcon(.sparkles, size: 16)
                .foregroundStyle(AppTheme.accent)
                .frame(width: 16, alignment: .center)

            Text(readiness.unlockHint)
                .font(.app(size: AppType.footnote, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.inset, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityLabel(readiness.unlockHint)
    }

    private var metricsAccessibility: String {
        var parts = [
            "\(L10n.string("Spent")) \(store.format(spentAmount))",
        ]
        if let dailyAverage {
            parts.append("\(L10n.string("Pace")) \(store.format(dailyAverage))/day")
        }
        parts.append(daysLeftLabel)
        return parts.joined(separator: ", ")
    }

    private var accessibilityText: String {
        if let forecast {
            return "\(L10n.string("Spending forecast")), \(store.format(forecast.projectedTotal)) \(L10n.string("by month end")), \(metricsAccessibility)"
        }
        let hint = readiness?.unlockHint ?? L10n.string("More spending history needed")
        return "\(L10n.string("Spending forecast")), \(L10n.string("Building your forecast")), \(metricsAccessibility), \(hint)"
    }
}
