//
//  FinancialGoal.swift
//  Pock
//

import Foundation
import SwiftUI

enum GoalKind: String, Codable, CaseIterable, Identifiable {
    case emergency
    case vacation
    case home
    case vehicle
    case education
    case gadget
    case gift
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .emergency: L10n.string("Emergency")
        case .vacation: L10n.string("Vacation")
        case .home: L10n.string("Home")
        case .vehicle: L10n.string("Vehicle")
        case .education: L10n.string("Education")
        case .gadget: L10n.string("Gadget")
        case .gift: L10n.string("Gift")
        case .other: L10n.string("Other")
        }
    }

    var imageName: String {
        "goal-\(rawValue)"
    }

    /// Goal accent colors — same 3-token palette as category icons.
    /// warm `#F28C33` · accent `#0A85FF` · income `#269E6B`
    var color: Color {
        switch self {
        case .vacation, .gadget, .gift:
            Color(red: 0.949, green: 0.549, blue: 0.200) // warm #F28C33
        case .home, .vehicle, .education, .other:
            Color(red: 0.039, green: 0.522, blue: 1.000) // accent #0A85FF
        case .emergency:
            Color(red: 0.149, green: 0.620, blue: 0.420) // income #269E6B
        }
    }
}

struct GoalContribution: Identifiable, Codable, Equatable {
    var id: UUID
    var amount: Double
    var date: Date
    var note: String

    init(
        id: UUID = UUID(),
        amount: Double,
        date: Date = .now,
        note: String = ""
    ) {
        self.id = id
        self.amount = amount
        self.date = date
        self.note = note
    }

    var isWithdrawal: Bool { amount < 0 }
}

struct FinancialGoal: Identifiable, Codable, Equatable {
    var id: UUID
    var name: String
    var targetAmount: Double
    var kind: GoalKind
    var deadline: Date?
    var createdAt: Date
    var contributions: [GoalContribution]

    init(
        id: UUID = UUID(),
        name: String,
        targetAmount: Double,
        kind: GoalKind,
        deadline: Date? = nil,
        createdAt: Date = .now,
        contributions: [GoalContribution] = []
    ) {
        self.id = id
        self.name = name
        self.targetAmount = targetAmount
        self.kind = kind
        self.deadline = deadline
        self.createdAt = createdAt
        self.contributions = contributions
    }

    var savedAmount: Double {
        max(contributions.reduce(0) { $0 + $1.amount }, 0)
    }

    var remainingAmount: Double {
        max(targetAmount - savedAmount, 0)
    }

    var progress: Double {
        guard targetAmount > 0 else { return 0 }
        return min(savedAmount / targetAmount, 1)
    }

    var isCompleted: Bool {
        targetAmount > 0 && savedAmount >= targetAmount
    }

    func deadlineLabel(now: Date = .now, calendar: Calendar = .current) -> String? {
        guard let deadline else { return nil }
        if isCompleted { return L10n.string("Reached") }

        let start = calendar.startOfDay(for: now)
        let end = calendar.startOfDay(for: deadline)
        let days = calendar.dateComponents([.day], from: start, to: end).day ?? 0

        if days < 0 { return L10n.string("Overdue") }
        if days == 0 { return L10n.string("Due today") }
        if days == 1 { return L10n.string("1 day left") }
        return L10n.string("\(days) days left")
    }

    var isOverdue: Bool {
        guard let deadline, !isCompleted else { return false }
        return calendarStart(deadline) < calendarStart(.now)
    }

    private func calendarStart(_ date: Date) -> Date {
        Calendar.current.startOfDay(for: date)
    }
}
