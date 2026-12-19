import Planner
import SwiftUI

struct NotificationSettingsView: View {
    @Environment(NotificationScheduler.self) private var scheduler
    @Environment(PermissionCenter.self) private var permissionCenter
    @Environment(\.platformCapabilities) private var capabilities

    var body: some View {
        Form {
            NotificationPermissionPromptSection()
            Section {
                Toggle(String(localized: "Notifications.Request.Action", table: "Permissions"), isOn: binding(
                    get: { scheduler.isEnabled },
                    set: {
                        await scheduler.setEnabled($0)
                        await permissionCenter.refresh(.notifications)
                    }
                ))
                .disabled(permissionCenter.isBlocked(.notifications))
                .accessibilityIdentifier("NotificationsEnabledToggle")
            }
            Section(String(localized: "NotifyAbout", table: "Notifications")) {
                notificationLink(.eventNotifications, included: scheduler.includesEvents)
                notificationLink(.reminderNotifications, included: scheduler.includesReminders)
            }
            SnoozeDurationsSection()
            if capabilities.supports(.alarms) {
                AlarmSnoozeSection()
            }
        }
        .settingsCategoryStyle(.notifications)
        .task(id: permissionCenter.status(of: .notifications)) {
            await scheduler.replan()
        }
    }

    private func notificationLink(_ category: SettingsCategory, included: Bool) -> some View {
        let enabled = scheduler.isEnabled && included && !permissionCenter.isBlocked(.notifications)
        return NavigationLink {
            SettingsCategoryView(category: category)
        } label: {
            LabeledContent {
                Text(enabled
                    ? String(localized: "Status.On", table: "Notifications")
                    : String(localized: "Status.Off", table: "Notifications"))
            } label: {
                SettingsIconLabel(category: category)
            }
        }
        .accessibilityIdentifier(category.accessibilityIdentifier)
    }

    private func binding(get: @escaping () -> Bool, set: @escaping (Bool) async -> Void) -> Binding<Bool> {
        Binding(get: get, set: { newValue in Task { await set(newValue) } })
    }
}
