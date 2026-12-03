//
//  NotificationSettingsView.swift
//  Pock
//

import SwiftUI
import UIKit

struct NotificationSettingsView: View {
    @Environment(TransactionStore.self) private var store
    @Environment(NotificationManager.self) private var notifications

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if notifications.permission == .denied {
                    deniedBanner
                }

                AppGrouped {
                    settingsToggle("Goal deadlines", isOn: binding(\.goalRemindersEnabled))
                        .appRowSeparator(visible: true, inset: 16)

                    settingsToggle("Budget alerts", isOn: binding(\.budgetAlertsEnabled))
                        .appRowSeparator(visible: true, inset: 16)

                    settingsToggle("Daily log reminder", isOn: binding(\.logReminderEnabled))

                    if store.notificationSettings.logReminderEnabled {
                        Divider()
                            .padding(.leading, 16)

                        DatePicker(
                            "Time",
                            selection: logReminderTime,
                            displayedComponents: .hourAndMinute
                        )
                        .font(.app(size: AppType.title, weight: .medium))
                        .foregroundStyle(AppTheme.textPrimary)
                        .padding(.vertical, 10)
                        .padding(.horizontal, AppLayout.rowH)
                        .tint(AppTheme.accent)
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
        .task {
            await notifications.refreshPermission()
        }
    }

    private var deniedBanner: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Notifications are off")
                .font(.app(size: AppType.headline, weight: .semibold))
                .foregroundStyle(AppTheme.textPrimary)
            Text("Allow Pock in iOS Settings to get alerts. The in-app inbox still works.")
                .font(.app(size: AppType.subhead, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)

            Button("Open iOS Settings") {
                guard let url = URL(string: UIApplication.openNotificationSettingsURLString) else { return }
                UIApplication.shared.open(url)
            }
            .font(.app(size: AppType.headline, weight: .semibold))
            .foregroundStyle(AppTheme.accent)
            .padding(.top, 2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(AppLayout.card)
        .background(AppTheme.accentSoft, in: RoundedRectangle(cornerRadius: AppLayout.radius, style: .continuous))
    }

    private func settingsToggle(_ title: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            Text(title)
                .font(.app(size: AppType.title, weight: .medium))
                .foregroundStyle(AppTheme.textPrimary)
        }
        .tint(AppTheme.accent)
        .padding(.vertical, 14)
        .padding(.horizontal, AppLayout.rowH)
    }

    private func binding(_ keyPath: WritableKeyPath<NotificationSettings, Bool>) -> Binding<Bool> {
        Binding(
            get: { store.notificationSettings[keyPath: keyPath] },
            set: { enabled in
                var settings = store.notificationSettings
                settings[keyPath: keyPath] = enabled
                store.updateNotificationSettings(settings)
                if enabled {
                    Task {
                        _ = await notifications.requestAuthorization()
                        store.syncNotifications()
                    }
                }
            }
        )
    }

    private var logReminderTime: Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(from: store.notificationSettings.logReminderDateComponents)
                    ?? Calendar.current.date(bySettingHour: 20, minute: 0, second: 0, of: .now)
                    ?? .now
            },
            set: { date in
                var settings = store.notificationSettings
                let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                settings.logReminderHour = parts.hour ?? 20
                settings.logReminderMinute = parts.minute ?? 0
                store.updateNotificationSettings(settings)
            }
        )
    }
}

#Preview {
    NavigationStack {
        NotificationSettingsView()
    }
    .environment(TransactionStore())
    .environment(NotificationManager.shared)
}
