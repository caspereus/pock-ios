//
//  NetWorthHistoryChart.swift
//  Pock
//

import SwiftUI
import Charts

struct NetWorthHistoryChart: View {
    @Environment(TransactionStore.self) private var store
    @Environment(\.proStore) private var proStore

    @State private var selectedPeriod: NetWorthChartPeriod = .oneYear
    @State private var selectedDate: Date?
    @State private var isChartReady = false
    @State private var points: [NetWorthChartPoint] = []
    @State private var chartInterval = DateInterval(start: .now, end: .now)

    private var calendar: Calendar { .current }

    private var historyVersion: Int {
        var hasher = Hasher()
        hasher.combine(store.netWorthSnapshots.count)
        if let last = store.netWorthSnapshots.last {
            hasher.combine(last.date.timeIntervalSinceReferenceDate)
            hasher.combine(last.value)
        }
        hasher.combine(store.netWorth)
        hasher.combine(store.netWorthHistoryStart?.timeIntervalSinceReferenceDate)
        return hasher.finalize()
    }

    private var chartPoints: [AppChartPoint] {
        points.map { AppChartPoint(date: $0.date, value: $0.value) }
    }

    private var displayedPoint: NetWorthChartPoint? {
        guard !points.isEmpty else { return nil }
        if let selectedDate {
            return nearestPoint(to: selectedDate)
        }
        return points.last
    }

    private var startValue: Double {
        points.first?.value ?? 0
    }

    private var displayedValue: Double {
        displayedPoint?.value ?? store.netWorth
    }

    private var change: Double {
        displayedValue - startValue
    }

    private var lineColor: Color {
        if change > 0 { return AppTheme.income }
        if change < 0 { return AppTheme.expense }
        return AppTheme.accent
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Total")
                    .font(.app(size: AppType.headline, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
                Spacer(minLength: 8)
                Text(headerDateText)
                    .font(.app(size: AppType.footnote, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
                    .contentTransition(.opacity)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(store.display(displayedValue))
                    .font(.app(size: AppType.hero, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.textPrimary)
                    .contentTransition(.numericText())
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    .privacySensitive()
                    .animation(.snappy(duration: 0.2), value: displayedPoint?.date)
                    .accessibilityLabel(store.format(displayedValue))

                changeCaption
            }

            if !isChartReady {
                Color.clear.frame(height: AppChartStyle.height)
            } else if points.count < 2 {
                emptyPlaceholder
            } else {
                AppTimeSeriesChart(
                    points: chartPoints,
                    lineColor: lineColor,
                    selectedDate: selectedDate,
                    showsArea: true,
                    showsEndpoint: false,
                    interpolation: .linear,
                    axisDates: axisDates,
                    axisLabel: { selectedPeriod.axisLabel(for: $0, in: chartInterval) },
                    onSelect: { selectedDate = $0 }
                )
            }

            AppChartPeriodPicker(
                periods: Array(NetWorthChartPeriod.allCases),
                selection: $selectedPeriod,
                title: { $0.title },
                accessibilityTitle: { $0.accessibilityTitle },
                tint: proStore.headerStyle.themeTint
            )
        }
        .padding(AppLayout.card)
        .appGrouped()
        .onAppear {
            refreshPoints()
            guard !isChartReady else { return }
            DispatchQueue.main.async {
                isChartReady = true
            }
        }
        .onChange(of: selectedPeriod) { _, _ in
            selectedDate = nil
            refreshPoints()
        }
        .onChange(of: historyVersion) { _, _ in
            refreshPoints()
        }
        .accessibilityLabel("Net worth history")
    }

    private var axisDates: [Date] {
        guard points.count >= 2 else { return points.map(\.date) }
        let last = points.count - 1
        let indices = [0, last / 3, (2 * last) / 3, last]
        var seen = Set<Date>()
        return indices.compactMap { index in
            let date = points[index].date
            return seen.insert(date).inserted ? date : nil
        }
    }

    private func refreshPoints() {
        let interval = selectedPeriod.interval(
            containing: .now,
            calendar: calendar,
            historyStart: store.netWorthHistoryStart
        )
        chartInterval = interval
        let next = store.netWorthHistory(in: interval, calendar: calendar)
        if next != points {
            points = next
        }
    }

    private func nearestPoint(to date: Date) -> NetWorthChartPoint? {
        let day = calendar.startOfDay(for: date)
        var low = 0
        var high = points.count - 1
        var best: NetWorthChartPoint?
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

    private var headerDateText: String {
        guard let point = displayedPoint else { return "" }
        if selectedDate != nil {
            return point.date.formatted(.dateTime.month(.abbreviated).day().year())
        }
        return "Today"
    }

    private var changeCaption: some View {
        HStack(spacing: 6) {
            if abs(change) < 0.5 {
                Text(flatChangeText)
                    .font(.app(size: AppType.footnote, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary)
            } else {
                AppIcon(change > 0 ? .arrowUpRight : .arrowDownRight)
                    .font(.system(size: 10, weight: .bold))
                Text(store.format(change, signed: true))
                    .font(.app(size: AppType.footnote, weight: .semibold, design: .rounded))
                if let percent = percentText {
                    Text(percent)
                        .font(.app(size: AppType.footnote, weight: .semibold))
                }
                Text(periodChangeLabel)
                    .font(.app(size: AppType.footnote, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
            }
        }
        .foregroundStyle(lineColor)
        .privacySensitive()
        .accessibilityElement(children: .combine)
    }

    private var flatChangeText: String {
        selectedDate == nil ? "No change \(periodChangeLabel)" : "No change from the start of this period"
    }

    private var periodChangeLabel: String {
        if selectedDate != nil { return "since start" }
        switch selectedPeriod {
        case .oneYear: return "this year"
        case .ytd: return "year to date"
        case .threeMonths: return "in 3 months"
        case .oneMonth: return "this month"
        case .all: return "all time"
        }
    }

    private var percentText: String? {
        guard startValue != 0 else { return nil }
        let percent = (change / abs(startValue)) * 100
        let absPercent = abs(percent)
        let prefix = percent >= 0 ? "+" : "−"
        if absPercent < 10 {
            return String(format: "%@%.1f%%", prefix, absPercent)
        }
        return String(format: "%@%.0f%%", prefix, absPercent)
    }

    private var emptyPlaceholder: some View {
        Text("Not enough history yet")
            .font(.app(size: AppType.footnote, weight: .medium))
            .foregroundStyle(AppTheme.textSecondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 28)
    }
}

#Preview {
    NetWorthHistoryChart()
        .environment(TransactionStore())
        .padding()
        .background(AppTheme.background)
}
