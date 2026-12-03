//
//  AppNotification.swift
//  Pock
//

import Foundation

struct NotificationSettings: Codable, Equatable {
    var goalRemindersEnabled: Bool
    var budgetAlertsEnabled: Bool
    var logReminderEnabled: Bool
    var logReminderHour: Int
    var logReminderMinute: Int

    static let `default` = NotificationSettings(
        goalRemindersEnabled: true,
        budgetAlertsEnabled: true,
        logReminderEnabled: false,
        logReminderHour: 20,
        logReminderMinute: 0
    )

    var logReminderDateComponents: DateComponents {
        DateComponents(hour: logReminderHour, minute: logReminderMinute)
    }

    init(
        goalRemindersEnabled: Bool,
        budgetAlertsEnabled: Bool,
        logReminderEnabled: Bool,
        logReminderHour: Int,
        logReminderMinute: Int
    ) {
        self.goalRemindersEnabled = goalRemindersEnabled
        self.budgetAlertsEnabled = budgetAlertsEnabled
        self.logReminderEnabled = logReminderEnabled
        self.logReminderHour = logReminderHour
        self.logReminderMinute = logReminderMinute
    }

    enum CodingKeys: String, CodingKey {
        case goalRemindersEnabled, budgetAlertsEnabled, logReminderEnabled, logReminderHour, logReminderMinute
        case billRemindersEnabled // legacy key, decoded and discarded
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        goalRemindersEnabled = try container.decode(Bool.self, forKey: .goalRemindersEnabled)
        budgetAlertsEnabled = try container.decodeIfPresent(Bool.self, forKey: .budgetAlertsEnabled) ?? true
        // Discard legacy billRemindersEnabled — just decode to skip the key.
        _ = try container.decodeIfPresent(Bool.self, forKey: .billRemindersEnabled)
        logReminderEnabled = try container.decode(Bool.self, forKey: .logReminderEnabled)
        logReminderHour = try container.decode(Int.self, forKey: .logReminderHour)
        logReminderMinute = try container.decode(Int.self, forKey: .logReminderMinute)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(goalRemindersEnabled, forKey: .goalRemindersEnabled)
        try container.encode(budgetAlertsEnabled, forKey: .budgetAlertsEnabled)
        try container.encode(logReminderEnabled, forKey: .logReminderEnabled)
        try container.encode(logReminderHour, forKey: .logReminderHour)
        try container.encode(logReminderMinute, forKey: .logReminderMinute)
    }
}

enum GoalReminderKind: String, Codable, CaseIterable, Identifiable {
    case week
    case day
    case today
    case overdue

    var id: String { rawValue }

    var inboxSubtitle: String {
        switch self {
        case .week: L10n.string("7 days left")
        case .day: L10n.string("1 day left")
        case .today: L10n.string("Due today")
        case .overdue: L10n.string("Overdue")
        }
    }

    func fireDate(deadline: Date, calendar: Calendar = .current, hour: Int = 9) -> Date? {
        let dueDay = calendar.startOfDay(for: deadline)
        let day: Date?
        switch self {
        case .week:
            day = calendar.date(byAdding: .day, value: -7, to: dueDay)
        case .day:
            day = calendar.date(byAdding: .day, value: -1, to: dueDay)
        case .today:
            day = dueDay
        case .overdue:
            day = calendar.date(byAdding: .day, value: 1, to: dueDay)
        }
        guard let day else { return nil }
        return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day) ?? day
    }
}

enum BudgetAlertKind: String, Codable, CaseIterable, Identifiable {
    case near
    case over

    var id: String { rawValue }

    var notificationKind: AppNotificationKind {
        switch self {
        case .near: .budgetNear
        case .over: .budgetOver
        }
    }
}

enum AppNotificationKind: String, Codable, Equatable {
    case goalWeek
    case goalDay
    case goalToday
    case goalOverdue
    case logReminder
    case budgetNear
    case budgetOver
    case billTomorrow

    init(_ reminder: GoalReminderKind) {
        switch reminder {
        case .week: self = .goalWeek
        case .day: self = .goalDay
        case .today: self = .goalToday
        case .overdue: self = .goalOverdue
        }
    }

    var goalReminderKind: GoalReminderKind? {
        switch self {
        case .goalWeek: .week
        case .goalDay: .day
        case .goalToday: .today
        case .goalOverdue: .overdue
        case .logReminder, .budgetNear, .budgetOver, .billTomorrow: nil
        }
    }

    var inboxSubtitle: String {
        switch self {
        case .goalWeek: GoalReminderKind.week.inboxSubtitle
        case .goalDay: GoalReminderKind.day.inboxSubtitle
        case .goalToday: GoalReminderKind.today.inboxSubtitle
        case .goalOverdue: GoalReminderKind.overdue.inboxSubtitle
        case .logReminder: L10n.string("Add a transaction")
        case .budgetNear: L10n.string("80% of the limit")
        case .budgetOver: L10n.string("Over budget")
        case .billTomorrow: L10n.string("Legacy")
        }
    }

    var isGoal: Bool {
        goalReminderKind != nil
    }

    var isBudget: Bool {
        self == .budgetNear || self == .budgetOver
    }

    /// Legacy bill notifications — kept for decode compatibility; pruned on sync.
    var isBill: Bool {
        self == .billTomorrow
    }
}

struct AppNotification: Identifiable, Codable, Equatable {
    var id: String
    var kind: AppNotificationKind
    var title: String
    var remainingAmount: Double?
    var goalID: UUID?
    var recurringID: UUID?
    var category: SpendCategory?
    var fireDate: Date
    var isRead: Bool
    var createdAt: Date

    init(
        id: String,
        kind: AppNotificationKind,
        title: String,
        remainingAmount: Double? = nil,
        goalID: UUID? = nil,
        recurringID: UUID? = nil,
        category: SpendCategory? = nil,
        fireDate: Date,
        isRead: Bool = false,
        createdAt: Date = .now
    ) {
        self.id = id
        self.kind = kind
        self.title = title
        self.remainingAmount = remainingAmount
        self.goalID = goalID
        self.recurringID = recurringID
        self.category = category
        self.fireDate = fireDate
        self.isRead = isRead
        self.createdAt = createdAt
    }
}

enum NotificationIdentifier {
    static func goal(_ id: UUID, kind: GoalReminderKind) -> String {
        "goal.\(id.uuidString).\(kind.rawValue)"
    }

    static func log(on date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        let year = parts.year ?? 0
        let month = parts.month ?? 0
        let day = parts.day ?? 0
        return String(format: "log.%04d-%02d-%02d", year, month, day)
    }

    static func budget(
        _ category: SpendCategory,
        around date: Date,
        period: BudgetPeriod,
        kind: BudgetAlertKind,
        calendar: Calendar = .current
    ) -> String {
        switch period {
        case .monthly:
            let parts = calendar.dateComponents([.year, .month], from: date)
            let year = parts.year ?? 0
            let monthNumber = parts.month ?? 0
            return String(format: "budget.%04d-%02d.%@.%@", year, monthNumber, category.rawValue, kind.rawValue)
        case .weekly:
            let parts = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
            let year = parts.yearForWeekOfYear ?? 0
            let week = parts.weekOfYear ?? 0
            return String(
                format: "budget.w.%04d-%02d.%@.%@",
                year,
                week,
                category.rawValue,
                kind.rawValue
            )
        }
    }

    // bill identifier removed — legacy bill notifications are pruned on sync.
}

enum NotificationDestination: Equatable {
    case add
    case notifications
    case goal(UUID)
    case budget
    case recurring(UUID)
    case trip(UUID)
    case trips

    var route: AppRoute {
        switch self {
        case .add: .add
        case .notifications: .notifications
        case .goal(let id): .goal(id)
        case .budget: .budget
        case .recurring(let id): .recurring(id)
        case .trip(let id): .trip(id)
        case .trips: .trips
        }
    }
}

struct PlannedLocalNotification: Equatable {
    var id: String
    var kind: AppNotificationKind
    var title: String
    var body: String
    var remainingAmount: Double? = nil
    var goalID: UUID? = nil
    var recurringID: UUID? = nil
    var category: SpendCategory? = nil
    var fireDate: Date
    var destination: NotificationDestination
}
