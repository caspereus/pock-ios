//
//  SpendingDayCell.swift
//  Pock
//

import SwiftUI

/// Shared day cell for month calendar and week strip.
struct SpendingDayCell: View {
    let dayNumber: Int
    var weekdaySymbol: String? = nil
    let isToday: Bool
    let isFuture: Bool
    let expense: Double
    let income: Double
    let peakExpense: Double
    var showsIncome: Bool = true
    let amountText: String?
    let accessibilityLabel: String

    private var hasSpending: Bool { expense > 0 }
    private var hasIncome: Bool { income > 0 }
    private var showsIncomeMark: Bool { showsIncome && hasIncome }

    private var intensity: Double {
        Self.heatIntensity(expense: expense, peak: peakExpense)
    }

    /// Amounts stay neutral so heat fill can carry intensity; green only for income-only days.
    private var amountTint: Color {
        if hasSpending { return AppTheme.textPrimary }
        if showsIncome, hasIncome { return AppTheme.income }
        return AppTheme.textSecondary
    }

    private var fill: Color {
        if hasSpending {
            return AppTheme.accent.opacity(intensity)
        }
        if showsIncome, hasIncome {
            return AppTheme.income.opacity(0.14)
        }
        if isToday {
            return AppTheme.accentSoft
        }
        return .clear
    }

    private var numberColor: Color {
        if isToday { return .white }
        if isFuture { return AppTheme.textSecondary }
        return AppTheme.textPrimary
    }

    var body: some View {
        VStack(spacing: 4) {
            if let weekdaySymbol {
                Text(weekdaySymbol)
                    .font(.app(size: AppType.caption, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary)
            }

            Text("\(dayNumber)")
                .font(.app(size: AppType.headline, weight: isToday ? .bold : .semibold))
                .foregroundStyle(numberColor)
                .frame(width: 28, height: 28)
                .background {
                    if isToday {
                        Circle().fill(AppTheme.accent)
                    }
                }

            if let amountText {
                Text(amountText)
                    .font(.app(size: AppType.caption, weight: .semibold, design: .rounded))
                    .foregroundStyle(amountTint)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity)
                    .accessibilityHidden(true)
            } else {
                Color.clear
                    .frame(height: 13)
            }
        }
        .padding(.horizontal, 2)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .frame(minHeight: weekdaySymbol == nil ? 56 : 72)
        .background {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(fill)
        }
        .overlay {
            if isToday {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(AppTheme.accent.opacity(0.4), lineWidth: 1.5)
            }
        }
        .overlay(alignment: .topTrailing) {
            if showsIncomeMark {
                Circle()
                    .fill(AppTheme.income)
                    .frame(width: 6, height: 6)
                    .padding(5)
                    .accessibilityHidden(true)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .opacity(isFuture ? 0.4 : 1)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityHint("Shows transactions for this day")
    }

    static func heatIntensity(expense: Double, peak: Double) -> Double {
        guard peak > 0, expense > 0 else { return 0 }
        // Soft brand-blue wash: readable amounts stay primary on top.
        return 0.12 + 0.36 * (expense / peak)
    }

    static let heatSteps: [Double] = [0.12, 0.22, 0.34, 0.48]
}

/// Less → More spending intensity scale used under calendar grids.
struct SpendingCalendarLegend: View {
    var showsIncome: Bool = false

    var body: some View {
        HStack(spacing: AppLayout.rowIconSpacing) {
            HStack(spacing: 6) {
                Text("Less")
                    .font(.app(size: AppType.caption, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)

                HStack(spacing: 3) {
                    ForEach(Array(SpendingDayCell.heatSteps.enumerated()), id: \.offset) { _, step in
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(AppTheme.accent.opacity(step))
                            .frame(width: 10, height: 10)
                    }
                }
                .accessibilityHidden(true)

                Text("More")
                    .font(.app(size: AppType.caption, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Spending intensity from less to more")

            Spacer(minLength: 8)

            if showsIncome {
                HStack(spacing: 6) {
                    Circle()
                        .fill(AppTheme.income)
                        .frame(width: 6, height: 6)
                    Text("Income")
                        .font(.app(size: AppType.caption, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }
        }
    }
}
