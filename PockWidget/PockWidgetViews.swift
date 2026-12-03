//
//  PockWidgetViews.swift
//  PockWidget
//

import SwiftUI
import WidgetKit

enum WidgetTheme {
    /// Flat Pock Blue — matches Home header (`AppTheme.accent` / `headerFill`).
    static let headerFill = Color(red: 0.04, green: 0.52, blue: 1.0)
    static let income = Color(red: 0.22, green: 0.78, blue: 0.55)
    static let expense = Color(red: 1.0, green: 0.62, blue: 0.58)
    static let caution = Color(red: 1.0, green: 0.82, blue: 0.42)
    static let headerMuted = Color.white.opacity(0.82)
    static let headerSecondary = Color.white.opacity(0.7)
    static let track = Color.white.opacity(0.22)
    static let monthDotMuted = Color.white.opacity(0.22)
    static let monthExpense = Color(red: 0.95, green: 0.38, blue: 0.38)

    static func budgetBarColor(for budget: WidgetBudget) -> Color {
        if budget.isOver { expense }
        else if budget.isNear { caution }
        else { Color(red: budget.categoryRed, green: budget.categoryGreen, blue: budget.categoryBlue) }
    }

    static func budgetPercentColor(for budget: WidgetBudget) -> Color {
        if budget.isOver { expense }
        else if budget.isNear { caution }
        else { .white }
    }

    static func monthStatusColor(for snapshot: WidgetSnapshot) -> Color {
        if snapshot.isIncomeAhead { income }
        else if snapshot.isExpenseAhead { monthExpense }
        else { .white }
    }
}

enum WidgetType {
    static func format(
        _ amount: Double,
        snapshot: WidgetSnapshot,
        signed: Bool = false,
        compact: Bool
    ) -> String {
        WidgetCurrency.format(
            amount,
            currencyCode: snapshot.currencyCode,
            signed: signed,
            compact: compact
        )
    }
}

struct WidgetWordmark: View {
    var size: CGFloat = 18
    var color: Color = .white

    var body: some View {
        Image("BrandLogo")
            .resizable()
            .renderingMode(.template)
            .scaledToFit()
            .frame(height: size)
            .foregroundStyle(color)
            .accessibilityLabel(L10n.string("Pock"))
    }
}

struct SmallBalanceWidget: View {
    var snapshot: WidgetSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            WidgetWordmark(size: 16)

            Spacer(minLength: 6)

            VStack(alignment: .leading, spacing: 4) {
                Text(L10n.string("Net this month"))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(WidgetTheme.headerMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Text(WidgetType.format(snapshot.monthBalance, snapshot: snapshot, signed: true, compact: true))
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .minimumScaleFactor(0.55)
                    .lineLimit(1)
                    .privacySensitive()
            }

            Spacer(minLength: 6)

            HStack(alignment: .top, spacing: 12) {
                flowChip(
                    title: L10n.string("Income"),
                    amount: snapshot.monthIncome,
                    tint: WidgetTheme.income
                )
                flowChip(
                    title: L10n.string("Expense"),
                    amount: snapshot.monthExpense,
                    tint: Color.white.opacity(0.92)
                )
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .widgetBackground(WidgetTheme.headerFill)
        .widgetURL(PockURL.home)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(smallAccessibility)
    }

    private func flowChip(title: String, amount: Double, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(WidgetTheme.headerSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(WidgetType.format(amount, snapshot: snapshot, compact: true))
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(tint)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
                .privacySensitive()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var smallAccessibility: String {
        L10n.string(
            "Net this month \(WidgetType.format(snapshot.monthBalance, snapshot: snapshot, signed: true, compact: false))"
        )
    }
}

struct SmallBudgetWidget: View {
    var snapshot: WidgetSnapshot

    var body: some View {
        Group {
            if let budget = snapshot.focusBudget {
                budgetContent(budget)
            } else {
                emptyContent
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .widgetBackground(WidgetTheme.headerFill)
        .widgetURL(PockURL.budget)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel)
    }

    private func budgetContent(_ budget: WidgetBudget) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                WidgetWordmark(size: 16)
                Spacer(minLength: 4)
                Text("\(budget.percent)%")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(WidgetTheme.budgetPercentColor(for: budget))
                    .privacySensitive(false)
            }

            Spacer(minLength: 6)

            VStack(alignment: .leading, spacing: 4) {
                Text(budget.categoryTitle)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(WidgetTheme.headerMuted)
                    .lineLimit(1)

                Text(WidgetType.format(abs(budget.remaining), snapshot: snapshot, compact: true))
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(budget.isOver ? WidgetTheme.expense : .white)
                    .minimumScaleFactor(0.55)
                    .lineLimit(1)
                    .privacySensitive()

                Text(budget.isOver ? L10n.string("Over budget") : L10n.string("Left to spend"))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(WidgetTheme.headerSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            progressBar(for: budget)
        }
    }

    private var emptyContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            WidgetWordmark(size: 16)

            Spacer(minLength: 10)

            Image("icon-chart-bar")
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: 18, height: 18)
                .foregroundStyle(.white.opacity(0.92))
                .frame(width: 32, height: 32)
                .background(Color.white.opacity(0.18), in: Circle())

            Spacer(minLength: 8)

            Text(L10n.string("Budget"))
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
            Text(L10n.string("Set a monthly limit"))
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(WidgetTheme.headerMuted)
                .lineLimit(2)
        }
    }

    private func progressBar(for budget: WidgetBudget) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(WidgetTheme.track)
                Capsule()
                    .fill(WidgetTheme.budgetBarColor(for: budget))
                    .frame(
                        width: max(
                            geo.size.width * budget.visualProgress,
                            budget.spent > 0 ? 6 : 0
                        )
                    )
            }
        }
        .frame(height: 6)
    }

    private var accessibilityLabel: String {
        guard let budget = snapshot.focusBudget else {
            return L10n.string("Set a monthly limit")
        }
        if budget.isOver {
            return "\(budget.categoryTitle). \(L10n.string("Over budget")) \(WidgetType.format(abs(budget.remaining), snapshot: snapshot, compact: false))"
        }
        return "\(budget.categoryTitle). \(WidgetType.format(budget.remaining, snapshot: snapshot, compact: false)) \(L10n.string("Left to spend"))"
    }
}

struct SmallBudgetsWidget: View {
    var snapshot: WidgetSnapshot

    var body: some View {
        Group {
            if snapshot.budgets.isEmpty {
                emptyContent
            } else {
                listContent
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .widgetBackground(WidgetTheme.headerFill)
        .widgetURL(PockURL.budget)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel)
    }

    private var listContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            WidgetWordmark(size: 16)

            Spacer(minLength: 8)

            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(snapshot.budgets.prefix(3))) { budget in
                    budgetRow(budget)
                }
            }

            Spacer(minLength: 0)
        }
    }

    private var emptyContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            WidgetWordmark(size: 16)

            Spacer(minLength: 10)

            Image("icon-chart-bar")
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: 18, height: 18)
                .foregroundStyle(.white.opacity(0.92))
                .frame(width: 32, height: 32)
                .background(Color.white.opacity(0.18), in: Circle())

            Spacer(minLength: 8)

            Text(L10n.string("Budgets"))
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
            Text(L10n.string("Set a monthly limit"))
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(WidgetTheme.headerMuted)
                .lineLimit(2)
        }
    }

    private func budgetRow(_ budget: WidgetBudget) -> some View {
        HStack(spacing: 8) {
            Circle()
                .fill(Color(red: budget.categoryRed, green: budget.categoryGreen, blue: budget.categoryBlue))
                .frame(width: 8, height: 8)

            Text(budget.categoryTitle)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Spacer(minLength: 4)

            Text("\(budget.percent)%")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(WidgetTheme.budgetPercentColor(for: budget))
                .lineLimit(1)
        }
    }

    private var accessibilityLabel: String {
        guard !snapshot.budgets.isEmpty else {
            return L10n.string("Set a monthly limit")
        }
        return snapshot.budgets.prefix(3).map { "\($0.categoryTitle) \($0.percent)%" }.joined(separator: ", ")
    }
}

struct SmallMonthWidget: View {
    var snapshot: WidgetSnapshot

    @Environment(\.calendar) private var calendar

    private var dayCount: Int { snapshot.monthDayCount(calendar: calendar) }
    private var elapsedDays: Int { snapshot.monthElapsedDays(calendar: calendar) }
    private var leadingBlanks: Int { snapshot.monthLeadingBlanks(calendar: calendar) }
    private var percent: Int { snapshot.monthProgressPercent(calendar: calendar) }
    private var activityByDay: [Int: WidgetMonthDay] {
        Dictionary(uniqueKeysWithValues: (snapshot.monthDays ?? []).map { ($0.day, $0) })
    }

    private var cells: [Int?] {
        var result: [Int?] = Array(repeating: nil, count: leadingBlanks)
        result.append(contentsOf: (1...dayCount).map(Optional.some))
        while result.count % 7 != 0 {
            result.append(nil)
        }
        return result
    }

    private var rows: [[Int?]] {
        stride(from: 0, to: cells.count, by: 7).map { start in
            Array(cells[start..<min(start + 7, cells.count)])
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                WidgetWordmark(size: 16)

                Spacer(minLength: 8)

                Text("\(percent)%")
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundStyle(WidgetTheme.headerMuted)
                    .lineLimit(1)
                    .privacySensitive(false)
            }

            Spacer(minLength: 12)

            VStack(spacing: 9) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    HStack(spacing: 0) {
                        ForEach(Array(row.enumerated()), id: \.offset) { _, day in
                            Group {
                                if let day {
                                    Circle()
                                        .fill(dotColor(for: day))
                                        .frame(width: 8, height: 8)
                                } else {
                                    Color.clear
                                        .frame(width: 8, height: 8)
                                }
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity)

            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetBackground(WidgetTheme.headerFill)
        .widgetURL(PockURL.home)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel)
    }

    private func dotColor(for day: Int) -> Color {
        guard day <= elapsedDays else { return WidgetTheme.monthDotMuted }
        guard let activity = activityByDay[day] else { return WidgetTheme.monthDotMuted }
        if activity.hasSpending { return WidgetTheme.monthExpense }
        if activity.hasIncome { return WidgetTheme.income }
        return WidgetTheme.monthDotMuted
    }

    private var accessibilityLabel: String {
        let progress = "\(L10n.string("Month")) \(percent)%"
        return "\(progress). Red marks spending days and green marks income-only days."
    }
}

private extension View {
    func widgetBackground<Background: View>(_ background: Background) -> some View {
        containerBackground(for: .widget) { background }
    }
}
