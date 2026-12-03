//
//  NotificationCenterView.swift
//  Pock
//

import SwiftUI
import UIKit

struct NotificationCenterView: View {
    @Environment(TransactionStore.self) private var store
    @Environment(NotificationManager.self) private var notifications
    @Environment(AppTabRouter.self) private var tabs

    private var sections: [(title: String, items: [AppNotification])] {
        let calendar = Calendar.current
        var today: [AppNotification] = []
        var yesterday: [AppNotification] = []
        var earlier: [AppNotification] = []

        for item in store.notifications.sorted(by: { $0.fireDate > $1.fireDate }) {
            if calendar.isDateInToday(item.fireDate) {
                today.append(item)
            } else if calendar.isDateInYesterday(item.fireDate) {
                yesterday.append(item)
            } else {
                earlier.append(item)
            }
        }

        return [
            ("Today", today),
            ("Yesterday", yesterday),
            ("Earlier", earlier),
        ].filter { !$0.items.isEmpty }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppLayout.section) {
                if store.notifications.isEmpty {
                    emptyState
                } else {
                    ForEach(sections, id: \.title) { section in
                        notificationSection(section.title, items: section.items)
                    }
                }
            }
            .padding(.horizontal, AppLayout.screen)
            .padding(.top, AppLayout.screenTop)
            .padding(.bottom, AppLayout.screenBottom)
            .appReadableWidth()
        }
        .background(AppTheme.background.ignoresSafeArea())
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
        .hidesSystemTabBar()
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                HStack(spacing: 12) {
                    if store.unreadNotificationCount > 0 {
                        Button("Read all") {
                            store.markAllNotificationsRead()
                        }
                        .font(.app(size: AppType.footnote, weight: .semibold))
                    }

                    NavigationLink {
                        NotificationSettingsView()
                    } label: {
                        AppIcon(.settings)
                            .font(.system(size: 16, weight: .semibold))
                    }
                    .accessibilityLabel("Notification settings")
                }
            }
        }
        .task {
            await notifications.refreshPermission()
            if notifications.permission == .notDetermined,
               store.notificationSettings.goalRemindersEnabled
                || store.notificationSettings.budgetAlertsEnabled
            {
                let granted = await notifications.requestAuthorization()
                if granted {
                    store.syncNotifications()
                }
            }
        }
    }

    private func notificationSection(_ title: String, items: [AppNotification]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.app(size: AppType.footnote, weight: .semibold))
                .foregroundStyle(AppTheme.textSecondary)
                .padding(.horizontal, 4)

            AppGrouped {
                ForEach(items) { item in
                    SwipeToDelete {
                        store.deleteNotification(item)
                    } content: {
                        notificationRow(item)
                            .appRowSeparator(visible: !items.isLast(item), inset: 68)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func notificationRow(_ item: AppNotification) -> some View {
        if item.kind == .logReminder {
            Button {
                store.markNotificationRead(item.id)
                tabs.pendingRoute = .add
            } label: {
                NotificationRow(item: item)
            }
            .buttonStyle(.plain)
        } else if item.kind.isBudget {
            NavigationLink {
                BudgetView()
                    .onAppear { store.markNotificationRead(item.id) }
            } label: {
                NotificationRow(item: item)
            }
            .buttonStyle(.plain)
        } else if let goalID = item.goalID, store.goal(id: goalID) != nil {
            NavigationLink {
                GoalDetailView(goalID: goalID)
                    .onAppear { store.markNotificationRead(item.id) }
            } label: {
                NotificationRow(item: item)
            }
            .buttonStyle(.plain)
        } else {
            Button {
                store.markNotificationRead(item.id)
            } label: {
                NotificationRow(item: item)
            }
            .buttonStyle(.plain)
        }
    }

    private var emptyState: some View {
        FullPageEmptyState(
            icon: .bell,
            illustration: .notifications,
            title: "No notifications yet",
            actionTitle: notificationActionTitle,
            action: notificationAction,
            fillsBackground: false,
            placement: .scroll
        )
    }

    private var notificationActionTitle: String? {
        switch notifications.permission {
        case .notDetermined: "Enable reminders"
        case .denied: "Open iOS Settings"
        default: nil
        }
    }

    private var notificationAction: (() -> Void)? {
        switch notifications.permission {
        case .notDetermined:
            return {
                Task {
                    let granted = await notifications.requestAuthorization()
                    if granted {
                        store.syncNotifications()
                    }
                }
            }
        case .denied:
            return {
                guard let url = URL(string: UIApplication.openNotificationSettingsURLString) else { return }
                UIApplication.shared.open(url)
            }
        default:
            return nil
        }
    }

}

private struct NotificationRow: View {
    @Environment(TransactionStore.self) private var store
    let item: AppNotification

    var body: some View {
        HStack(alignment: .top, spacing: AppLayout.rowIconSpacing) {
            icon
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(item.title)
                        .font(.app(size: AppType.headline, weight: item.isRead ? .medium : .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(2)

                    Spacer(minLength: 8)

                    Text(timeLabel)
                        .font(.app(size: AppType.caption, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                }

                Text(item.kind.inboxSubtitle)
                    .font(.app(size: AppType.subhead, weight: .medium))
                    .foregroundStyle(
                        item.kind == .goalOverdue || item.kind == .budgetOver
                            ? AppTheme.expense
                            : AppTheme.textSecondary
                    )

                if let remaining = item.remainingAmount {
                    Text(remainingCaption(remaining))
                        .font(.app(size: AppType.subhead, weight: .semibold, design: .rounded))
                        .foregroundStyle(AppTheme.textPrimary)
                }
            }

            if !item.isRead {
                Circle()
                    .fill(AppTheme.accent)
                    .frame(width: 8, height: 8)
                    .padding(.top, 6)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 12)
        .padding(.horizontal, AppLayout.rowH)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .opacity(item.isRead ? 0.72 : 1)
    }

    @ViewBuilder
    private var icon: some View {
        if item.kind == .logReminder {
            AppIcon(.circlePlus)
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(AppTheme.accent)
                .frame(width: AppLayout.rowIcon, height: AppLayout.rowIcon)
                .accessibilityHidden(true)
        } else if item.kind.isBudget, let category = item.category {
            CategoryIcon(category: category, size: AppLayout.rowIcon)
        } else if let goalID = item.goalID, let goal = store.goal(id: goalID) {
            GoalKindIcon(kind: goal.kind, size: AppLayout.rowIcon)
        } else {
            AppIcon(.flag)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(AppTheme.accent)
                .frame(width: AppLayout.rowIcon, height: AppLayout.rowIcon)
                .accessibilityHidden(true)
        }
    }

    private func remainingCaption(_ remaining: Double) -> String {
        switch item.kind {
        case .budgetNear:
            return "\(store.display(remaining)) left"
        case .budgetOver:
            return "\(store.display(remaining)) over"
        default:
            return "\(store.display(remaining)) to go"
        }
    }

    private var timeLabel: String {
        let calendar = Calendar.current
        if calendar.isDateInToday(item.fireDate) {
            return item.fireDate.formatted(date: .omitted, time: .shortened)
        }
        if calendar.isDateInYesterday(item.fireDate) {
            return "Yesterday"
        }
        return item.fireDate.formatted(.dateTime.month(.abbreviated).day())
    }
}

#Preview {
    NavigationStack {
        NotificationCenterView()
    }
    .environment(TransactionStore())
    .environment(NotificationManager.shared)
    .environment(AppTabRouter())
}
