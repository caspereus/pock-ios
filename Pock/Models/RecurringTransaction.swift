//
//  RecurringTransaction.swift
//  Pock
//

import Foundation

enum RecurringFrequency: String, Codable, CaseIterable, Identifiable {
    case daily
    case weekly
    case monthly
    case yearly

    var id: String { rawValue }

    var title: String {
        switch self {
        case .daily: L10n.string("Daily")
        case .weekly: L10n.string("Weekly")
        case .monthly: L10n.string("Monthly")
        case .yearly: L10n.string("Yearly")
        }
    }

    var summary: String {
        switch self {
        case .daily: L10n.string("Every day")
        case .weekly: L10n.string("Every week")
        case .monthly: L10n.string("Every month")
        case .yearly: L10n.string("Every year")
        }
    }

    var calendarComponent: Calendar.Component {
        switch self {
        case .daily: .day
        case .weekly: .weekOfYear
        case .monthly: .month
        case .yearly: .year
        }
    }
}

struct RecurringTransaction: Identifiable, Codable, Equatable {
    var id: UUID
    var title: String
    var amount: Double
    var type: TransactionType
    var category: SpendCategory
    var note: String
    var frequency: RecurringFrequency
    var startDate: Date
    var endDate: Date?
    var isActive: Bool
    var lastPostedDate: Date?
    var createdAt: Date

    init(
        id: UUID = UUID(),
        title: String,
        amount: Double,
        type: TransactionType,
        category: SpendCategory,
        note: String = "",
        frequency: RecurringFrequency,
        startDate: Date,
        endDate: Date? = nil,
        isActive: Bool = true,
        lastPostedDate: Date? = nil,
        createdAt: Date = .now
    ) {
        self.id = id
        self.title = title
        self.amount = amount
        self.type = type
        self.category = category
        self.note = note
        self.frequency = frequency
        self.startDate = startDate
        self.endDate = endDate
        self.isActive = isActive
        self.lastPostedDate = lastPostedDate
        self.createdAt = createdAt
    }

    var signedAmount: Double {
        type == .income ? amount : -amount
    }

    func makeTransaction(on date: Date) -> Transaction {
        Transaction(
            title: title,
            amount: amount,
            type: type,
            category: category,
            date: date,
            note: note,
            recurringID: id
        )
    }

    func occurrenceDate(offset: Int, calendar: Calendar = .current) -> Date? {
        calendar.date(byAdding: frequency.calendarComponent, value: offset, to: startDate)
            .map { calendar.startOfDay(for: $0) }
    }

    func datesToPost(through limit: Date, calendar: Calendar = .current, maxCount: Int = 400) -> [Date] {
        let until = calendar.startOfDay(for: limit)
        let end = endDate.map { calendar.startOfDay(for: $0) }
        let last = lastPostedDate.map { calendar.startOfDay(for: $0) }
        let start = calendar.startOfDay(for: startDate)

        var dates: [Date] = []
        var offset = 0
        while dates.count < maxCount && offset < 2_500 {
            guard let date = occurrenceDate(offset: offset, calendar: calendar) else { break }
            offset += 1
            if date < start { continue }
            if date > until { break }
            if let end, date > end { break }
            if let last, date <= last { continue }
            dates.append(date)
        }
        return dates
    }

    func billReminderFireDate(calendar: Calendar = .current, hour: Int = 9) -> Date? {
        guard isActive, frequency != .daily else { return nil }
        guard let due = nextDueDate(calendar: calendar) else { return nil }
        guard let dayBefore = calendar.date(byAdding: .day, value: -1, to: due) else { return nil }
        return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: dayBefore) ?? dayBefore
    }

    func nextDueDate(calendar: Calendar = .current) -> Date? {
        let end = endDate.map { calendar.startOfDay(for: $0) }
        let last = lastPostedDate.map { calendar.startOfDay(for: $0) }
        var offset = 0
        while offset < 2_500 {
            guard let date = occurrenceDate(offset: offset, calendar: calendar) else { return nil }
            offset += 1
            if let end, date > end { return nil }
            if let last, date <= last { continue }
            return date
        }
        return nil
    }

    func latestOccurrence(before date: Date, calendar: Calendar = .current) -> Date? {
        let limit = calendar.startOfDay(for: date)
        let end = endDate.map { calendar.startOfDay(for: $0) }
        var latest: Date?
        var offset = 0
        while offset < 2_500 {
            guard let occurrence = occurrenceDate(offset: offset, calendar: calendar) else { break }
            offset += 1
            if occurrence >= limit { break }
            if let end, occurrence > end { break }
            latest = occurrence
        }
        return latest
    }

    func statusLabel(now: Date = .now, calendar: Calendar = .current) -> String {
        if !isActive { return "Paused" }
        if let end = endDate, calendar.startOfDay(for: end) < calendar.startOfDay(for: now) {
            return "Ended"
        }
        guard let next = nextDueDate(calendar: calendar) else { return "Ended" }
        if calendar.isDateInToday(next) { return "Due today" }
        if next < calendar.startOfDay(for: now) { return "Due \(next.formatted(.dateTime.month(.abbreviated).day()))" }
        return "Next \(next.formatted(.dateTime.month(.abbreviated).day()))"
    }
}
