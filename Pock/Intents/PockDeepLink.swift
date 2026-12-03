//
//  PockDeepLink.swift
//  Pock
//

import Foundation
import Observation

@Observable
@MainActor
final class PockDeepLink {
    static let shared = PockDeepLink()

    var destination: PockOpenDestination?

    private init() {}

    func queue(_ destination: PockOpenDestination) {
        self.destination = destination
    }

    func consume() -> PockOpenDestination? {
        let value = destination
        destination = nil
        return value
    }

    func pullPending() {
        if let pending = PockPendingOpen.consume() {
            destination = pending
        }
    }

    func handle(_ url: URL) {
        if PockURL.isAdd(url) {
            destination = .add
        } else if PockURL.isScan(url) {
            destination = .scan
        } else if PockURL.isNotifications(url) {
            NotificationManager.shared.open(.notifications)
        } else if let goalID = PockURL.isGoal(url) {
            NotificationManager.shared.open(.goal(goalID))
        } else if let tripID = PockURL.tripID(from: url) {
            NotificationManager.shared.open(.trip(tripID))
        } else if PockURL.isTrips(url) {
            NotificationManager.shared.open(.trips)
        } else if PockURL.isBudget(url) {
            NotificationManager.shared.open(.budget)
        }
    }
}
