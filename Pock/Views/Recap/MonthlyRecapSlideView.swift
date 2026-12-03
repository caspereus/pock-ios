//
//  MonthlyRecapSlideView.swift
//  Pock
//

import SwiftUI

struct MonthlyRecapSlideView: View {
    @Environment(TransactionStore.self) private var store

    let data: MonthlyRecapData
    let slide: MonthlyRecapSlide
    var contentPhase: RecapContentPhase
    var hideAmounts: Bool
    var topChromeInset: CGFloat = 88
    var bottomSafeInset: CGFloat = 20
    var onShare: () -> Void

    var body: some View {
        Group {
            switch slide.type {
            case .intro:
                introSlide
            case .totalSpending:
                totalSlide
            case .topCategory:
                topCategorySlide
            case .funBehavior:
                funBehaviorSlide
            case .biggestDay:
                biggestDaySlide
            case .monthComparison:
                comparisonSlide
            case .goals:
                goalsSlide
            case .insight:
                insightSlide
            case .finale:
                finaleSlide
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 28)
        .padding(.top, topChromeInset + 12)
        .padding(.bottom, bottomSafeInset + 16)
    }

    // MARK: - Intro

    private var introSlide: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 24)

            staged(0) {
                BrandLogo(style: .home, color: .white)
                    .padding(.bottom, 22)
            }

            staged(0) {
                Text(
                    data.isFirstTrackedMonth
                        ? L10n.string("Your first month with Pock")
                        : L10n.string("Your \(data.monthName) with Pock")
                )
                    .font(.app(size: 40, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(3)
                    .minimumScaleFactor(0.7)
                    .fixedSize(horizontal: false, vertical: true)
            }

            staged(1) {
                Text(L10n.string("Let’s see where your money went."))
                    .font(.app(size: AppType.headline, weight: .medium))
                    .foregroundStyle(.white.opacity(0.72))
                    .padding(.top, 18)
            }

            Spacer()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Total

    private var totalSlide: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 60)

            staged(0) {
                Text(L10n.string("You spent"))
                    .font(.app(size: AppType.title, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.78))
            }

            staged(1) {
                Text(hideAmounts ? "••••••" : data.formattedTotalText)
                    .font(.app(size: 52, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(0.45)
                    .padding(.top, 10)
                    .privacySensitive()
            }

            staged(2) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(L10n.string("This month"))
                        .font(.app(size: AppType.headline, weight: .medium))
                        .foregroundStyle(.white.opacity(0.7))

                    if let comparison = data.comparison, !comparison.isSame, !hideAmounts {
                        Text(comparisonLine(comparison))
                            .font(.app(size: AppType.footnote, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.88))
                    }
                }
                .padding(.top, 16)
            }

            Spacer()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Top category

    private var topCategorySlide: some View {
        Group {
            if let top = data.topCategory {
                VStack(spacing: 0) {
                    Spacer(minLength: 40)

                    staged(0) {
                        Text(L10n.string("Your money had a favorite"))
                            .font(.app(size: AppType.title, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.78))
                            .multilineTextAlignment(.center)
                    }

                    staged(1) {
                        CategoryIcon(category: top.category, size: 120)
                            .padding(.top, 36)
                            .shadow(color: top.category.color.opacity(0.45), radius: 28, y: 10)
                    }

                    staged(2) {
                        VStack(spacing: 10) {
                            Text(top.category.title)
                                .font(.app(size: 36, weight: .bold))
                                .foregroundStyle(.white)

                            Text(hideAmounts ? "••••••" : store.format(top.amount))
                                .font(.app(size: 28, weight: .bold, design: .rounded))
                                .foregroundStyle(.white.opacity(0.92))
                                .contentTransition(.numericText())
                                .privacySensitive()

                            Text(L10n.string("Your #1 category this month"))
                                .font(.app(size: AppType.footnote, weight: .medium))
                                .foregroundStyle(.white.opacity(0.65))
                                .padding(.top, 4)
                        }
                        .padding(.top, 28)
                    }

                    Spacer()
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    // MARK: - Fun behavior

    private var funBehaviorSlide: some View {
        Group {
            if let fun = data.funBehavior {
                VStack(alignment: .leading, spacing: 0) {
                    Spacer(minLength: 50)

                    staged(0) {
                        Text(fun.headline)
                            .font(.app(size: 34, weight: .bold))
                            .foregroundStyle(.white)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    staged(1) {
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Text("\(fun.count)")
                                .font(.app(size: 72, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .contentTransition(.numericText())

                            if let category = fun.category {
                                CategoryIcon(category: category, size: 56)
                            }
                        }
                        .padding(.top, 28)
                    }

                    staged(2) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(fun.detail)
                                .font(.app(size: AppType.headline, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.88))

                            if !hideAmounts {
                                Text(L10n.string("\(store.format(fun.amount)) total"))
                                    .font(.app(size: AppType.footnote, weight: .medium))
                                    .foregroundStyle(.white.opacity(0.65))
                                    .privacySensitive()
                            }
                        }
                        .padding(.top, 12)
                    }

                    Spacer()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    // MARK: - Biggest day

    private var biggestDaySlide: some View {
        Group {
            if let day = data.biggestDay {
                VStack(alignment: .leading, spacing: 0) {
                    Spacer(minLength: 36)

                    staged(0) {
                        Text(L10n.string("\(day.dayLabel) was expensive."))
                            .font(.app(size: 32, weight: .bold))
                            .foregroundStyle(.white)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    staged(1) {
                        Text(hideAmounts ? "••••••" : store.format(day.amount))
                            .font(.app(size: 48, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .contentTransition(.numericText())
                            .padding(.top, 18)
                            .privacySensitive()
                    }

                    staged(2) {
                        VStack(alignment: .leading, spacing: 18) {
                            Text(L10n.string("Your biggest spending day"))
                                .font(.app(size: AppType.footnote, weight: .medium))
                                .foregroundStyle(.white.opacity(0.65))

                            RecapMonthHeatStrip(
                                dayTotals: data.dayTotals,
                                peakDate: day.date,
                                monthStart: data.monthStart
                            )
                            .padding(.top, 4)
                        }
                        .padding(.top, 14)
                    }

                    Spacer()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    // MARK: - Comparison

    private var comparisonSlide: some View {
        Group {
            if let comparison = data.comparison {
                VStack(alignment: .leading, spacing: 0) {
                    Spacer(minLength: 60)

                    staged(0) {
                        Text(comparisonHeadline(comparison))
                            .font(.app(size: 34, weight: .bold))
                            .foregroundStyle(.white)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    staged(1) {
                        if comparison.isSame {
                            Text(L10n.string("About the same"))
                                .font(.app(size: 52, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(.top, 22)
                        } else {
                            Text("\(Int(abs(comparison.percentChange).rounded()))%")
                                .font(.app(size: 72, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .contentTransition(.numericText())
                                .padding(.top, 22)
                        }
                    }

                    staged(2) {
                        Text(comparisonDetail(comparison))
                            .font(.app(size: AppType.headline, weight: .medium))
                            .foregroundStyle(.white.opacity(0.72))
                            .padding(.top, 12)
                    }

                    Spacer()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    // MARK: - Goals

    private var goalsSlide: some View {
        Group {
            if let goals = data.goals {
                VStack(alignment: .leading, spacing: 0) {
                    Spacer(minLength: 50)

                    staged(0) {
                        Text(L10n.string("You’re getting closer."))
                            .font(.app(size: 34, weight: .bold))
                            .foregroundStyle(.white)
                    }

                    staged(1) {
                        Text(
                            goals.activeCount == 1
                                ? L10n.string("1 goal in progress")
                                : L10n.string("\(goals.activeCount) goals in progress")
                        )
                        .font(.app(size: 44, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.top, 24)
                    }

                    staged(2) {
                        VStack(alignment: .leading, spacing: 12) {
                            if goals.monthSaved > 0 {
                                Text(
                                    hideAmounts
                                        ? L10n.string("Saved toward your goals this month")
                                        : L10n.string("\(store.format(goals.monthSaved)) saved this month")
                                )
                                .font(.app(size: AppType.headline, weight: .medium))
                                .foregroundStyle(.white.opacity(0.78))
                                .privacySensitive()
                            }

                            ForEach(goals.goalNames, id: \.self) { name in
                                Text(name)
                                    .font(.app(size: AppType.footnote, weight: .semibold))
                                    .foregroundStyle(.white.opacity(0.62))
                            }
                        }
                        .padding(.top, 16)
                    }

                    Spacer()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    // MARK: - Insight

    private var insightSlide: some View {
        Group {
            if let insight = data.insight {
                VStack(alignment: .leading, spacing: 0) {
                    Spacer(minLength: 70)

                    staged(0) {
                        Text(L10n.string("One thing stood out"))
                            .font(.app(size: AppType.title, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.72))
                    }

                    staged(1) {
                        Text(insight.headline)
                            .font(.app(size: 36, weight: .bold))
                            .foregroundStyle(.white)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 18)
                    }

                    staged(2) {
                        if let detail = insight.detail {
                            Text(detail)
                                .font(.app(size: AppType.headline, weight: .medium))
                                .foregroundStyle(.white.opacity(0.7))
                                .padding(.top, 14)
                        }
                    }

                    Spacer()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    // MARK: - Finale

    private var finaleSlide: some View {
        VStack(alignment: .leading, spacing: 0) {
            staged(0) {
                Text(L10n.string("My \(data.monthName)"))
                    .font(.app(size: 30, weight: .bold))
                    .foregroundStyle(.white)
            }

            staged(1) {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(data.highlights) { item in
                        finaleRow(item)
                    }
                }
                .padding(.top, 28)
            }

            Spacer(minLength: 20)

            staged(2) {
                VStack(spacing: 14) {
                    Button(action: onShare) {
                        Text(L10n.string("Share my month"))
                            .font(.app(size: AppType.title, weight: .bold))
                            .foregroundStyle(Color(red: 0.08, green: 0.16, blue: 0.36))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(.white, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func finaleRow(_ item: MonthlyRecapHighlight) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            AppIcon(finaleIcon(item.style), size: 20)
                .foregroundStyle(.white.opacity(0.85))
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 4) {
                Text(hideAmounts ? item.hiddenTitle : item.title)
                    .font(.app(size: 19, weight: .semibold))
                    .foregroundStyle(.white)

                if !hideAmounts, let subtitle = item.subtitle, item.style != .amount {
                    Text(subtitle)
                        .font(.app(size: 15, weight: .medium))
                        .foregroundStyle(.white.opacity(0.6))
                        .privacySensitive()
                }
            }
        }
    }

    // MARK: - Helpers

    private func staged<Content: View>(_ index: Int, @ViewBuilder content: () -> Content) -> some View {
        let visible = contentPhase.rawValue >= index
        return content()
            .opacity(visible ? 1 : 0)
            .offset(y: visible ? 0 : 14)
            .scaleEffect(visible ? 1 : 0.97, anchor: .leading)
    }

    private func comparisonLine(_ comparison: MonthlyRecapComparison) -> String {
        let percent = Int(abs(comparison.percentChange).rounded())
        if comparison.isLess {
            return L10n.string("\(percent)% less than \(comparison.previousMonthName)")
        }
        return L10n.string("\(percent)% more than \(comparison.previousMonthName)")
    }

    private func comparisonHeadline(_ comparison: MonthlyRecapComparison) -> String {
        if comparison.isSame {
            return L10n.string("Steady as she goes.")
        }
        if comparison.isLess {
            return L10n.string("Okay, this is nice.")
        }
        return L10n.string("A busier month.")
    }

    private func comparisonDetail(_ comparison: MonthlyRecapComparison) -> String {
        if comparison.isSame {
            return L10n.string("about the same as \(comparison.previousMonthName)")
        }
        if comparison.isLess {
            return L10n.string("less spending than \(comparison.previousMonthName)")
        }
        return L10n.string("more than \(comparison.previousMonthName) — no judgment")
    }

    private func finaleIcon(_ style: MonthlyRecapHighlight.Style) -> AppIconName {
        switch style {
        case .amount: .cash
        case .category: .star
        case .habit: .cup
        case .comparison: .trendingDown
        case .goals: .target
        }
    }
}

enum RecapContentPhase: Int, Equatable {
    case none = -1
    case headline = 0
    case hero = 1
    case support = 2
}

/// Minimal calendar heat strip — not a dashboard chart.
struct RecapMonthHeatStrip: View {
    let dayTotals: [(date: Date, amount: Double)]
    let peakDate: Date
    let monthStart: Date

    private var peak: Double {
        dayTotals.map(\.amount).max() ?? 1
    }

    var body: some View {
        let calendar = Calendar.current
        let days = calendar.range(of: .day, in: .month, for: monthStart)?.count ?? dayTotals.count

        HStack(spacing: 3) {
            ForEach(0..<days, id: \.self) { offset in
                let date = calendar.date(byAdding: .day, value: offset, to: monthStart) ?? monthStart
                let amount = dayTotals.first(where: { calendar.isDate($0.date, inSameDayAs: date) })?.amount ?? 0
                let intensity = peak > 0 ? amount / peak : 0
                let isPeak = calendar.isDate(date, inSameDayAs: peakDate)

                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(Color.white.opacity(0.12 + 0.78 * intensity))
                    .frame(maxWidth: .infinity)
                    .frame(height: isPeak ? 36 : 22 + CGFloat(intensity) * 14)
                    .overlay {
                        if isPeak {
                            RoundedRectangle(cornerRadius: 2, style: .continuous)
                                .strokeBorder(Color.white, lineWidth: 1.5)
                        }
                    }
            }
        }
        .frame(height: 40)
        .accessibilityHidden(true)
    }
}
