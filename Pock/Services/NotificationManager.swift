//
//  NotificationManager.swift
//  Pock
//

import Foundation
import UserNotifications
import Observation

@Observable
final class NotificationManager: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationManager()

    private(set) var permission: Permission = .notDetermined

    @ObservationIgnored
    var onOpen: ((NotificationDestination) -> Void)? {
        didSet { flushPendingOpen() }
    }

    @ObservationIgnored
    private var pendingOpen: NotificationDestination?
    @ObservationIgnored
    private weak var store: TransactionStore?

    enum Permission: Equatable {
        case notDetermined
        case denied
        case authorized

        var isAuthorized: Bool {
            self == .authorized
        }
    }

    private override init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }

    func configure(store: TransactionStore) {
        self.store = store
        UNUserNotificationCenter.current().delegate = self
        Task { await refreshPermission() }
    }

    func refreshPermission() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        permission = Permission(settings.authorizationStatus)
    }

    @discardableResult
    func requestAuthorization() async -> Bool {
        do {
            let granted = try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound, .badge])
            await refreshPermission()
            return granted
        } catch {
            await refreshPermission()
            return false
        }
    }

    func synchronize(store: TransactionStore) async {
        self.store = store
        await refreshPermission()
        store.catchUpNotifications()

        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        guard permission.isAuthorized else {
            center.removePendingNotificationRequests(withIdentifiers: pending.filter(\.isPockNotification).map(\.identifier))
            try? await center.setBadgeCount(store.unreadNotificationCount)
            return
        }

        let desired = Dictionary(uniqueKeysWithValues: store.plannedLocalNotifications()
            .map(UNNotificationRequest.make)
            .map { ($0.identifier, $0) })
        let existing = Dictionary(uniqueKeysWithValues: pending
            .filter { $0.isPockNotification && $0.trigger is UNCalendarNotificationTrigger }
            .map { ($0.identifier, $0) })
        let obsolete = existing.values.filter { desired[$0.identifier] == nil }
        center.removePendingNotificationRequests(withIdentifiers: obsolete.map(\.identifier))

        for request in desired.values where existing[request.identifier]?.matches(request) != true {
            do {
                try await center.add(request)
            } catch {
                // Skip a single failed request and keep the rest.
            }
        }
        try? await center.setBadgeCount(store.unreadNotificationCount)
    }

    func refreshBadge(from store: TransactionStore) async {
        try? await UNUserNotificationCenter.current().setBadgeCount(store.unreadNotificationCount)
    }

    func open(_ destination: NotificationDestination) {
        if let onOpen {
            onOpen(destination)
        } else {
            pendingOpen = destination
        }
    }

    private func flushPendingOpen() {
        guard let pendingOpen, let onOpen else { return }
        self.pendingOpen = nil
        onOpen(pendingOpen)
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        if let item = AppNotification.make(from: notification.request) {
            store?.recordDeliveredNotification(item)
        }
        completionHandler([.banner, .sound, .badge])
    }

    func deliverImmediate(_ items: [PlannedLocalNotification]) async {
        guard permission.isAuthorized, !items.isEmpty else { return }
        let center = UNUserNotificationCenter.current()
        for item in items {
            do {
                try await center.add(.makeImmediate(item))
            } catch {
                // Skip a single failed request and keep the rest.
            }
        }
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let request = response.notification.request
        if let item = AppNotification.make(from: request) {
            store?.recordDeliveredNotification(item, markRead: true)
        }
        if let destination = NotificationDestination(userInfo: request.content.userInfo) {
            open(destination)
        }
        completionHandler()
    }
}

private extension UNNotificationRequest {
    var isPockNotification: Bool {
        identifier.hasPrefix("goal.")
            || identifier.hasPrefix("log.")
            || identifier.hasPrefix("bill.")
            || identifier.hasPrefix("budget.")
    }

    func matches(_ other: UNNotificationRequest) -> Bool {
        guard let trigger = trigger as? UNCalendarNotificationTrigger,
              let otherTrigger = other.trigger as? UNCalendarNotificationTrigger
        else { return false }
        return trigger.dateComponents == otherTrigger.dateComponents
            && content.title == other.content.title
            && content.body == other.content.body
            && NSDictionary(dictionary: content.userInfo).isEqual(NSDictionary(dictionary: other.content.userInfo))
    }
}

extension NotificationManager.Permission {
    init(_ status: UNAuthorizationStatus) {
        switch status {
        case .authorized, .provisional, .ephemeral:
            self = .authorized
        case .denied:
            self = .denied
        case .notDetermined:
            self = .notDetermined
        @unknown default:
            self = .denied
        }
    }
}

extension AppNotification {
    static func make(from request: UNNotificationRequest) -> AppNotification? {
        let info = request.content.userInfo
        guard let kindRaw = info[NotificationPayload.kind] as? String,
              let kind = AppNotificationKind(rawValue: kindRaw)
        else { return nil }

        let goalID = (info[NotificationPayload.goalID] as? String).flatMap(UUID.init(uuidString:))
        let recurringID = (info[NotificationPayload.recurringID] as? String).flatMap(UUID.init(uuidString:))
        let category = (info[NotificationPayload.category] as? String).flatMap(SpendCategory.init(rawValue:))
        let remaining = (info[NotificationPayload.remaining] as? NSNumber)?.doubleValue
        let fireDate = (info[NotificationPayload.fireDate] as? NSNumber).map {
            Date(timeIntervalSince1970: $0.doubleValue)
        } ?? Date()

        return AppNotification(
            id: request.identifier,
            kind: kind,
            title: request.content.title,
            remainingAmount: remaining,
            goalID: goalID,
            recurringID: recurringID,
            category: category,
            fireDate: fireDate
        )
    }
}

extension NotificationDestination {
    init?(userInfo: [AnyHashable: Any]) {
        let raw = userInfo[NotificationPayload.destination] as? String
        switch raw {
        case NotificationPayload.add:
            self = .add
        case NotificationPayload.budget:
            self = .budget
        case NotificationPayload.goal:
            guard let id = (userInfo[NotificationPayload.goalID] as? String).flatMap(UUID.init(uuidString:)) else {
                return nil
            }
            self = .goal(id)
        case NotificationPayload.recurring:
            guard let id = (userInfo[NotificationPayload.recurringID] as? String).flatMap(UUID.init(uuidString:)) else {
                return nil
            }
            self = .recurring(id)
        default:
            return nil
        }
    }
}

enum NotificationPayload {
    static let kind = "kind"
    static let goalID = "goalID"
    static let remaining = "remaining"
    static let fireDate = "fireDate"
    static let destination = "destination"
    static let category = "category"
    static let recurringID = "recurringID"
    static let add = "add"
    static let goal = "goal"
    static let budget = "budget"
    static let recurring = "recurring"
    static let trip = "trip"
}

private extension UNNotificationRequest {
    static func make(_ planned: PlannedLocalNotification) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = planned.title
        content.body = planned.body
        content.sound = .default

        var info: [AnyHashable: Any] = [
            NotificationPayload.kind: planned.kind.rawValue,
            NotificationPayload.fireDate: planned.fireDate.timeIntervalSince1970,
            NotificationPayload.destination: {
                switch planned.destination {
                case .add: NotificationPayload.add
                case .budget: NotificationPayload.budget
                case .goal, .notifications: NotificationPayload.goal
                case .recurring: NotificationPayload.recurring
                case .trip, .trips: NotificationPayload.trip
                }
            }(),
        ]
        if let goalID = planned.goalID {
            info[NotificationPayload.goalID] = goalID.uuidString
        }
        if let recurringID = planned.recurringID {
            info[NotificationPayload.recurringID] = recurringID.uuidString
        }
        if let category = planned.category {
            info[NotificationPayload.category] = category.rawValue
        }
        if let remaining = planned.remainingAmount {
            info[NotificationPayload.remaining] = remaining
        }
        content.userInfo = info

        let parts = Calendar.current.dateComponents(
            [.year, .month, .day, .hour, .minute],
            from: planned.fireDate
        )
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        return UNNotificationRequest(identifier: planned.id, content: content, trigger: trigger)
    }

    static func makeImmediate(_ planned: PlannedLocalNotification) -> UNNotificationRequest {
        let request = make(planned)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.4, repeats: false)
        return UNNotificationRequest(
            identifier: planned.id,
            content: request.content,
            trigger: trigger
        )
    }
}
