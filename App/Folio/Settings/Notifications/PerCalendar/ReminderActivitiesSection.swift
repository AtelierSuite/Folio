#if os(iOS)
import ActivityKit
import Planner
import SwiftUI

struct ReminderActivitiesSection: View {
    @Environment(NotificationScheduler.self) private var scheduler
    @Environment(\.scenePhase) private var phase
    @AppStorage(ReminderActivities.settingsKey) private var enabled = false
    @State private var allowed = ActivityAuthorizationInfo().areActivitiesEnabled

    var body: some View {
        Section {
            Toggle(String(localized: "Toggle", table: "ReminderActivities"), isOn: $enabled)
                .disabled(!allowed && !enabled)
                .accessibilityIdentifier("GroupReminderActivities")
        } footer: {
            Text(allowed
                ? String(localized: "Footer", table: "ReminderActivities")
                : String(localized: "Disabled", table: "ReminderActivities"))
        }
        .onChange(of: enabled) { Task { await scheduler.replan() } }
        .onChange(of: phase) {
            allowed = ActivityAuthorizationInfo().areActivitiesEnabled
        }
    }
}
#endif
