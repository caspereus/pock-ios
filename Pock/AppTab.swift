//
//  AppTab.swift
//  Pock
//

import Foundation
import Observation

enum AppTab: Hashable {
    case home
    case history
    case insight
    case add
    case settings

    var title: String {
        switch self {
        case .home: L10n.string("Home")
        case .history: L10n.string("History")
        case .insight: L10n.string("Insight")
        case .add: L10n.string("Add")
        case .settings: L10n.string("More")
        }
    }

    var imageName: String {
        switch self {
        case .home: "tab-home"
        case .history: "tab-history"
        case .insight: "tab-insight"
        case .add: "tab-add"
        case .settings: "tab-settings"
        }
    }
}

enum AppAddSheet: Identifiable {
    case transaction

    var id: Self { self }
}

enum AppRoute: Equatable {
    case add
    case notifications
    case goal(UUID)
    case budget
    case recurring(UUID)
    case trip(UUID)
    case trips
}

@Observable
final class AppTabRouter {
    var selectedTab: AppTab = .home
    var pendingRoute: AppRoute?
    var showStorageRecovery = false
    var addSheet: AppAddSheet?
}
