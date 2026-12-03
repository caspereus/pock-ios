//
//  MonthlyRecapModels.swift
//  Pock
//

import Foundation
import SwiftUI

/// Shared slide kinds for Monthly Recap (and future Yearly / Trip recaps).
enum MonthlyRecapSlideType: String, CaseIterable, Identifiable, Hashable {
    case intro
    case totalSpending
    case topCategory
    case funBehavior
    case biggestDay
    case monthComparison
    case goals
    case insight
    case finale

    var id: String { rawValue }
}

struct MonthlyRecapSlide: Identifiable, Hashable {
    let type: MonthlyRecapSlideType
    var id: MonthlyRecapSlideType { type }
}

struct MonthlyRecapCategoryStat: Hashable {
    let category: SpendCategory
    let amount: Double
    let share: Double
}

struct MonthlyRecapFunBehavior: Hashable {
    enum Kind: String, Hashable {
        case coffee
        case merchant
        case food
        case transport
        case shopping
    }

    let kind: Kind
    let headline: String
    let detail: String
    let count: Int
    let amount: Double
    let category: SpendCategory?
    let merchantTitle: String?
}

struct MonthlyRecapBiggestDay: Hashable {
    let date: Date
    let amount: Double
    let dayLabel: String
    let weekdayLabel: String
}

struct MonthlyRecapComparison: Hashable {
    let previousTotal: Double
    let percentChange: Double
    let previousMonthName: String
    let isLess: Bool
    let isSame: Bool
}

struct MonthlyRecapGoalsSummary: Hashable {
    let activeCount: Int
    let monthSaved: Double
    let goalNames: [String]
}

struct MonthlyRecapInsight: Hashable {
    let headline: String
    let detail: String?
}

struct MonthlyRecapHighlight: Hashable, Identifiable {
    enum Style: String, Hashable {
        case amount
        case category
        case habit
        case comparison
        case goals
    }

    let id: String
    let style: Style
    let title: String
    let subtitle: String?
    /// Shown when amounts are visible.
    let amountText: String?
    /// Shown when amounts are hidden (never invents money figures).
    let hiddenTitle: String
}

/// Deterministic, read-only snapshot of one month — ready for story rendering.
struct MonthlyRecapData: Identifiable, Hashable {
    var id: Date { monthStart }
    let monthStart: Date
    let interval: DateInterval
    let monthName: String
    let monthTitle: String
    let year: Int
    let isCurrentMonth: Bool
    let isFirstTrackedMonth: Bool
    let totalSpent: Double
    let spendingCount: Int
    let dayTotals: [(date: Date, amount: Double)]
    let topCategory: MonthlyRecapCategoryStat?
    let funBehavior: MonthlyRecapFunBehavior?
    let biggestDay: MonthlyRecapBiggestDay?
    let comparison: MonthlyRecapComparison?
    let goals: MonthlyRecapGoalsSummary?
    let insight: MonthlyRecapInsight?
    let highlights: [MonthlyRecapHighlight]
    let slides: [MonthlyRecapSlide]

    /// Compact total for share cards (e.g. "Rp6.8M").
    let compactTotalText: String
    let formattedTotalText: String

    static func == (lhs: MonthlyRecapData, rhs: MonthlyRecapData) -> Bool {
        lhs.monthStart == rhs.monthStart
            && lhs.isFirstTrackedMonth == rhs.isFirstTrackedMonth
            && lhs.totalSpent == rhs.totalSpent
            && lhs.spendingCount == rhs.spendingCount
            && lhs.slides == rhs.slides
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(monthStart)
        hasher.combine(isFirstTrackedMonth)
        hasher.combine(totalSpent)
        hasher.combine(spendingCount)
    }
}

/// Normalized scene state for a single persistent background shape.
struct RecapShapeState: Equatable, Hashable {
    /// Center X as fraction of canvas width (0…1).
    var x: CGFloat
    /// Center Y as fraction of canvas height (0…1).
    var y: CGFloat
    /// Width as fraction of canvas width.
    var width: CGFloat
    /// Height as fraction of canvas height.
    var height: CGFloat
    var rotation: Double
    var blur: CGFloat
    var opacity: Double
    /// 0 = sharp rect, 0.5 = fully rounded.
    var cornerRadius: CGFloat
    /// Organic morph amount (0…1).
    var morph: CGFloat
    var hue: Double
    var saturation: Double
    var brightness: Double

    var color: Color {
        Color(hue: hue, saturation: saturation, brightness: brightness)
    }

    static let hidden = RecapShapeState(
        x: 0.5, y: 0.5, width: 0.01, height: 0.01,
        rotation: 0, blur: 0, opacity: 0,
        cornerRadius: 0.5, morph: 0,
        hue: 0.58, saturation: 0.7, brightness: 0.9
    )
}

struct RecapSceneState: Equatable, Hashable {
    var shapes: [RecapShapeState]

    static func state(for type: MonthlyRecapSlideType) -> RecapSceneState {
        switch type {
        case .intro:
            RecapSceneState(shapes: [
                RecapShapeState(x: 0.72, y: 0.78, width: 0.42, height: 0.22, rotation: -12, blur: 28, opacity: 0.55, cornerRadius: 0.5, morph: 0.15, hue: 0.58, saturation: 0.78, brightness: 0.92),
                RecapShapeState(x: 0.18, y: 0.22, width: 0.34, height: 0.18, rotation: 18, blur: 36, opacity: 0.35, cornerRadius: 0.5, morph: 0.2, hue: 0.62, saturation: 0.55, brightness: 0.78),
                RecapShapeState(x: 0.88, y: 0.12, width: 0.28, height: 0.14, rotation: 40, blur: 24, opacity: 0.28, cornerRadius: 0.5, morph: 0.1, hue: 0.72, saturation: 0.45, brightness: 0.95),
            ])
        case .totalSpending:
            RecapSceneState(shapes: [
                RecapShapeState(x: 0.50, y: 0.48, width: 1.15, height: 0.55, rotation: 0, blur: 42, opacity: 0.42, cornerRadius: 0.5, morph: 0.35, hue: 0.58, saturation: 0.82, brightness: 0.95),
                RecapShapeState(x: 0.15, y: 0.82, width: 0.45, height: 0.22, rotation: -20, blur: 30, opacity: 0.30, cornerRadius: 0.45, morph: 0.4, hue: 0.55, saturation: 0.65, brightness: 0.72),
                RecapShapeState(x: 0.88, y: 0.18, width: 0.32, height: 0.16, rotation: 25, blur: 22, opacity: 0.25, cornerRadius: 0.5, morph: 0.2, hue: 0.70, saturation: 0.40, brightness: 0.98),
            ])
        case .topCategory:
            RecapSceneState(shapes: [
                RecapShapeState(x: 0.50, y: 0.38, width: 1.05, height: 0.62, rotation: -8, blur: 38, opacity: 0.48, cornerRadius: 0.42, morph: 0.72, hue: 0.08, saturation: 0.72, brightness: 0.95),
                RecapShapeState(x: 0.82, y: 0.78, width: 0.40, height: 0.24, rotation: 16, blur: 26, opacity: 0.32, cornerRadius: 0.5, morph: 0.45, hue: 0.58, saturation: 0.70, brightness: 0.88),
                RecapShapeState(x: 0.12, y: 0.70, width: 0.28, height: 0.16, rotation: -30, blur: 20, opacity: 0.22, cornerRadius: 0.5, morph: 0.25, hue: 0.62, saturation: 0.50, brightness: 0.80),
            ])
        case .funBehavior:
            RecapSceneState(shapes: [
                RecapShapeState(x: 0.28, y: 0.42, width: 0.36, height: 0.20, rotation: -6, blur: 18, opacity: 0.50, cornerRadius: 0.5, morph: 0.08, hue: 0.08, saturation: 0.55, brightness: 0.78),
                RecapShapeState(x: 0.72, y: 0.38, width: 0.34, height: 0.18, rotation: 10, blur: 18, opacity: 0.45, cornerRadius: 0.5, morph: 0.08, hue: 0.58, saturation: 0.75, brightness: 0.92),
                RecapShapeState(x: 0.50, y: 0.72, width: 0.38, height: 0.20, rotation: 4, blur: 22, opacity: 0.40, cornerRadius: 0.5, morph: 0.12, hue: 0.70, saturation: 0.48, brightness: 0.90),
            ])
        case .biggestDay:
            RecapSceneState(shapes: [
                RecapShapeState(x: 0.50, y: 0.58, width: 1.20, height: 0.36, rotation: 0, blur: 34, opacity: 0.38, cornerRadius: 0.35, morph: 0.55, hue: 0.58, saturation: 0.70, brightness: 0.90),
                RecapShapeState(x: 0.22, y: 0.28, width: 0.30, height: 0.16, rotation: -14, blur: 20, opacity: 0.30, cornerRadius: 0.5, morph: 0.2, hue: 0.95, saturation: 0.55, brightness: 0.92),
                RecapShapeState(x: 0.86, y: 0.24, width: 0.26, height: 0.14, rotation: 22, blur: 18, opacity: 0.26, cornerRadius: 0.5, morph: 0.15, hue: 0.62, saturation: 0.45, brightness: 0.85),
            ])
        case .monthComparison:
            RecapSceneState(shapes: [
                RecapShapeState(x: 0.50, y: 0.45, width: 0.90, height: 0.48, rotation: 6, blur: 40, opacity: 0.40, cornerRadius: 0.48, morph: 0.50, hue: 0.42, saturation: 0.55, brightness: 0.88),
                RecapShapeState(x: 0.18, y: 0.78, width: 0.36, height: 0.18, rotation: -18, blur: 24, opacity: 0.28, cornerRadius: 0.5, morph: 0.3, hue: 0.58, saturation: 0.65, brightness: 0.90),
                RecapShapeState(x: 0.84, y: 0.16, width: 0.30, height: 0.16, rotation: 28, blur: 20, opacity: 0.24, cornerRadius: 0.5, morph: 0.2, hue: 0.72, saturation: 0.40, brightness: 0.95),
            ])
        case .goals:
            RecapSceneState(shapes: [
                RecapShapeState(x: 0.50, y: 0.40, width: 0.95, height: 0.50, rotation: 0, blur: 36, opacity: 0.36, cornerRadius: 0.5, morph: 0.40, hue: 0.55, saturation: 0.70, brightness: 0.94),
                RecapShapeState(x: 0.20, y: 0.75, width: 0.40, height: 0.20, rotation: -12, blur: 22, opacity: 0.30, cornerRadius: 0.5, morph: 0.25, hue: 0.45, saturation: 0.50, brightness: 0.82),
                RecapShapeState(x: 0.82, y: 0.72, width: 0.34, height: 0.18, rotation: 14, blur: 22, opacity: 0.28, cornerRadius: 0.5, morph: 0.25, hue: 0.62, saturation: 0.55, brightness: 0.88),
            ])
        case .insight:
            RecapSceneState(shapes: [
                RecapShapeState(x: 0.35, y: 0.50, width: 0.70, height: 0.55, rotation: -16, blur: 44, opacity: 0.40, cornerRadius: 0.40, morph: 0.65, hue: 0.62, saturation: 0.60, brightness: 0.88),
                RecapShapeState(x: 0.78, y: 0.32, width: 0.42, height: 0.28, rotation: 20, blur: 28, opacity: 0.32, cornerRadius: 0.45, morph: 0.45, hue: 0.58, saturation: 0.75, brightness: 0.95),
                RecapShapeState(x: 0.70, y: 0.80, width: 0.36, height: 0.18, rotation: 8, blur: 20, opacity: 0.26, cornerRadius: 0.5, morph: 0.2, hue: 0.08, saturation: 0.45, brightness: 0.90),
            ])
        case .finale:
            RecapSceneState(shapes: [
                RecapShapeState(x: 0.50, y: 0.55, width: 1.25, height: 0.70, rotation: 0, blur: 48, opacity: 0.45, cornerRadius: 0.45, morph: 0.55, hue: 0.58, saturation: 0.80, brightness: 0.92),
                RecapShapeState(x: 0.16, y: 0.22, width: 0.38, height: 0.20, rotation: -22, blur: 26, opacity: 0.34, cornerRadius: 0.5, morph: 0.3, hue: 0.70, saturation: 0.45, brightness: 0.95),
                RecapShapeState(x: 0.88, y: 0.18, width: 0.34, height: 0.18, rotation: 18, blur: 24, opacity: 0.30, cornerRadius: 0.5, morph: 0.25, hue: 0.95, saturation: 0.40, brightness: 0.92),
            ])
        }
    }
}
