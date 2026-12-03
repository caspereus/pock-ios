//
//  Trip.swift
//  Pock
//

import Foundation
import SwiftUI

struct Trip: Identifiable, Codable, Equatable {
    var id: UUID
    var name: String
    var startDate: Date
    var endDate: Date?
    var createdAt: Date
    var note: String

    init(
        id: UUID = UUID(),
        name: String,
        startDate: Date = .now,
        endDate: Date? = nil,
        createdAt: Date = .now,
        note: String = ""
    ) {
        self.id = id
        self.name = name
        self.startDate = startDate
        self.endDate = endDate
        self.createdAt = createdAt
        self.note = note
    }

    static let tint = Color(red: 0.20, green: 0.70, blue: 0.75)

    func dateLabel(calendar: Calendar = .current) -> String {
        let start = formatted(startDate, calendar: calendar)
        guard let endDate else { return start }
        if calendar.isDate(startDate, inSameDayAs: endDate) {
            return start
        }
        return "\(start) – \(formatted(endDate, calendar: calendar))"
    }

    func dayCount(calendar: Calendar = .current, now: Date = .now) -> Int {
        let start = calendar.startOfDay(for: startDate)
        let end = calendar.startOfDay(for: endDate ?? now)
        return max((calendar.dateComponents([.day], from: start, to: end).day ?? 0) + 1, 1)
    }

    func headerStatusLine(calendar: Calendar = .current, now: Date = .now) -> String {
        let dates = dateLabel(calendar: calendar)
        let today = calendar.startOfDay(for: now)
        if let endDate {
            let end = calendar.startOfDay(for: endDate)
            let remaining = calendar.dateComponents([.day], from: today, to: end).day ?? 0
            if remaining > 1 { return "\(dates) · \(remaining) days left" }
            if remaining == 1 { return "\(dates) · 1 day left" }
            if remaining == 0 { return "\(dates) · Last day" }
            return dates
        }
        let start = calendar.startOfDay(for: startDate)
        let day = max((calendar.dateComponents([.day], from: start, to: today).day ?? 0) + 1, 1)
        return "\(dates) · Day \(day)"
    }

    func overlaps(_ interval: DateInterval, calendar: Calendar = .current) -> Bool {
        let start = calendar.startOfDay(for: startDate)
        let lastDay = calendar.startOfDay(for: endDate ?? .now)
        let end = calendar.date(byAdding: .day, value: 1, to: lastDay) ?? lastDay
        return start < interval.end && end > interval.start
    }

    private func formatted(_ date: Date, calendar: Calendar) -> String {
        if calendar.isDate(date, equalTo: .now, toGranularity: .year) {
            return date.formatted(.dateTime.day().month(.abbreviated))
        }
        return date.formatted(.dateTime.day().month(.abbreviated).year())
    }
}
