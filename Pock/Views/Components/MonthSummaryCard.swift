//
//  MonthSummaryCard.swift
//  Pock
//

import SwiftUI

struct MonthSummaryCard: View {
    @Environment(TransactionStore.self) private var store

    @Binding var date: Date
    var period: InsightPeriod
    @Binding var type: TransactionType
    var tripID: UUID? = nil
    var onOpenBreakdown: (() -> Void)?
    var onOpenComparison: (() -> Void)?

    private var calendar: Calendar { .current }

    private var interval: DateInterval {
        period.interval(containing: date, calendar: calendar)
    }

    private var total: Double {
        store.total(for: type, in: interval, tripID: tripID)
    }

    private var caption: String {
        switch type {
        case .expense: "You've spent"
        case .income: "You've received"
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 12) {
                PeriodRulerStrip(date: $date, period: period)
                if !store.showSpendingOnly {
                    TransactionTypePicker(selection: $type)
                }
            }
            .appInsetPanel()

            DashedRule()
                .padding(.horizontal, 14)

            totalRow
        }
        .appInsightSurface()
        .onAppear { lockTypeIfNeeded() }
        .onChange(of: store.showSpendingOnly) { _, _ in
            lockTypeIfNeeded()
        }
    }

    private func lockTypeIfNeeded() {
        guard store.showSpendingOnly, type != .expense else { return }
        type = .expense
    }

    private var totalRow: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let onOpenBreakdown {
                Button(action: onOpenBreakdown) {
                    amountRow(showsChevron: true)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Shows \(type.title.lowercased()) by category")
            } else {
                amountRow(showsChevron: false)
            }

            if let comparison {
                if let onOpenComparison {
                    Button(action: onOpenComparison) {
                        comparisonRow(comparison, showsChevron: true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Shows \(period.vsTitle(for: date, calendar: calendar).lowercased())")
                } else {
                    comparisonRow(comparison, showsChevron: false)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .animation(.snappy(duration: 0.22), value: comparison?.text)
    }

    private func amountRow(showsChevron: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(caption)
                .font(.app(size: AppMoneyStyle.cardTitleSize, weight: AppMoneyStyle.cardTitleWeight))
                .foregroundStyle(AppTheme.textSecondary)

            Spacer(minLength: 8)

            AppMoneyText(
                text: store.display(total),
                style: .card,
                minimumScaleFactor: 0.6
            )

            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary.opacity(0.7))
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(caption) \(store.format(total))")
    }

    private func comparisonRow(
        _ comparison: (text: String, tint: Color, icon: AppIconName),
        showsChevron: Bool
    ) -> some View {
        HStack(spacing: 5) {
            AppIcon(comparison.icon, size: 10)
            Text(comparison.text)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .contentTransition(.opacity)

            Spacer(minLength: 4)

            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary.opacity(0.7))
            }
        }
        .font(.app(size: AppType.footnote, weight: .medium))
        .foregroundStyle(comparison.tint)
        .padding(.top, 8)
        .contentShape(Rectangle())
        .privacySensitive()
        .accessibilityElement(children: .combine)
        .accessibilityLabel(comparison.text)
    }

    private var previousDate: Date? {
        period.shifting(date, by: -1, calendar: calendar)
    }

    private var previousTotal: Double {
        guard let previousDate else { return 0 }
        let previousInterval = period.interval(containing: previousDate, calendar: calendar)
        return store.total(for: type, in: previousInterval, tripID: tripID)
    }

    private var previousNoun: String {
        guard let previousDate else { return "last period" }
        if period.isCurrent(date, calendar: calendar) {
            switch period {
            case .day: return "yesterday"
            case .week: return "last week"
            case .month: return previousDate.formatted(.dateTime.month(.wide))
            }
        }

        switch period {
        case .day:
            return previousDate.formatted(.dateTime.month(.abbreviated).day())
        case .week:
            return period.compactRangeLabel(for: previousDate, calendar: calendar)
        case .month:
            if calendar.isDate(previousDate, equalTo: date, toGranularity: .year) {
                return previousDate.formatted(.dateTime.month(.wide))
            }
            return previousDate.formatted(.dateTime.month(.wide).year())
        }
    }

    private var comparison: (text: String, tint: Color, icon: AppIconName)? {
        let current = total
        let previous = previousTotal
        guard current > 0 || previous > 0 else { return nil }

        let noun = previousNoun
        let delta = current - previous

        if abs(delta) < 0.5 {
            return ("Same as \(noun)", AppTheme.textSecondary, .equal)
        }

        let more = delta > 0
        let verb = more ? "more" : "less"
        let text = "\(store.format(abs(delta))) \(verb) than \(noun)"

        let tint: Color
        switch type {
        case .expense:
            tint = more ? AppTheme.expense : AppTheme.income
        case .income:
            tint = more ? AppTheme.income : AppTheme.textSecondary
        }

        return (text, tint, more ? .arrowUpRight : .arrowDownRight)
    }
}

private struct PeriodRulerStrip: View {
    @Binding var date: Date
    var period: InsightPeriod

    private var calendar: Calendar { .current }

    private var previousDate: Date {
        period.shifting(date, by: -1, calendar: calendar) ?? date
    }

    private var canGoForward: Bool {
        period.canGoForward(from: date, calendar: calendar)
    }

    private var todayFraction: CGFloat? {
        let previousInterval = period.interval(containing: previousDate, calendar: calendar)
        let currentInterval = period.interval(containing: date, calendar: calendar)
        let start = previousInterval.start
        let end = currentInterval.end
        let now = Date.now
        guard now >= start, now < end else { return nil }
        let span = end.timeIntervalSince(start)
        guard span > 0 else { return nil }
        return CGFloat(now.timeIntervalSince(start) / span)
    }

    var body: some View {
        HStack(spacing: 10) {
            navButton("chevron.left", enabled: true, label: period.previousStepLabel) {
                shift(by: -1)
            }

            VStack(spacing: 6) {
                periodLabels
                ticks
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 10)
            .background(AppTheme.insetDeep, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .gesture(
                DragGesture(minimumDistance: 24)
                    .onEnded { value in
                        if value.translation.width > 40 {
                            shift(by: -1)
                        } else if value.translation.width < -40 {
                            shift(by: 1)
                        }
                    }
            )

            navButton("chevron.right", enabled: canGoForward, label: period.nextStepLabel) {
                shift(by: 1)
            }
        }
    }

    private var periodLabels: some View {
        GeometryReader { geo in
            ZStack {
                Button {
                    shift(by: -1)
                } label: {
                    Text(period.shortLabel(for: previousDate, calendar: calendar))
                        .font(.app(size: AppType.caption, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary.opacity(0.7))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .buttonStyle(.plain)
                .position(x: geo.size.width * 0.26, y: geo.size.height / 2)

                Text(period.shortLabel(for: date, calendar: calendar))
                    .font(.app(size: AppType.footnote, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .position(x: geo.size.width * 0.62, y: geo.size.height / 2)
            }
        }
        .frame(height: 18)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(period.accessibilityLabel(for: date, calendar: calendar))
    }

    private var ticks: some View {
        GeometryReader { geo in
            ZStack {
                Canvas { context, size in
                    let count = 30
                    for index in 0...count {
                        let x = size.width * CGFloat(index) / CGFloat(count)
                        let tall = index % 5 == 0
                        let height: CGFloat = tall ? 12 : 7
                        var path = Path()
                        path.move(to: CGPoint(x: x, y: (size.height - height) / 2))
                        path.addLine(to: CGPoint(x: x, y: (size.height + height) / 2))
                        context.stroke(
                            path,
                            with: .color(AppTheme.textPrimary.opacity(tall ? 0.32 : 0.16)),
                            lineWidth: 1
                        )
                    }
                }

                if let todayFraction {
                    Capsule()
                        .fill(AppTheme.expense)
                        .frame(width: 2, height: 15)
                        .position(x: geo.size.width * todayFraction, y: geo.size.height / 2)
                }
            }
        }
        .frame(height: 20)
    }

    private func shift(by offset: Int) {
        guard let next = period.shifting(date, by: offset, calendar: calendar) else { return }
        if offset > 0, !period.canGoForward(from: date, calendar: calendar) {
            return
        }
        withAnimation(.snappy(duration: 0.22)) {
            date = next
        }
    }

    private func navButton(
        _ systemName: String,
        enabled: Bool,
        label: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(enabled ? AppTheme.textPrimary : AppTheme.textSecondary.opacity(0.35))
                .frame(width: 34, height: 34)
                .background(AppTheme.textPrimary.opacity(enabled ? 0.07 : 0.03), in: Circle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(label)
    }
}

