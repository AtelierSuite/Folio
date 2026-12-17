#if os(iOS)
import ActivityKit
import Planner
import UIKit

@MainActor
enum ReminderActivities {
    static let settingsKey = "Notifications.GroupReminderActivities"
    private typealias ReminderActivity = Activity<ReminderActivityAttributes>

    static func reconcile(_ reminders: [ReminderItem]) async {
        let existing = ReminderActivity.activities
        guard UserDefaults.standard.bool(forKey: settingsKey), ActivityAuthorizationInfo().areActivitiesEnabled else {
            for activity in existing {
                await replace(activity.id, with: nil)
            }
            return
        }
        let active = existing.filter { $0.activityState == .active || $0.activityState == .stale }
        let now = Date.now
        let plan = ReminderActivityPlan(
            reminders: reminders, now: now, activeStarts: active.map { $0.content.state.start }
        )
        var missing = plan.groups
        for activity in existing {
            let previous = activity.content.state
            guard let index = missing.firstIndex(where: { $0.start == previous.start }) else {
                await replace(activity.id, with: nil)
                continue
            }
            let group = missing.remove(at: index)
            if group != previous {
                await replace(activity.id, with: group)
            }
        }
        guard UIApplication.shared.applicationState == .active else { return }
        for group in missing where group.start > .now {
            do {
                _ = try ReminderActivity.request(
                    attributes: ReminderActivityAttributes(),
                    content: ActivityContent(state: group, staleDate: nil),
                    pushType: nil,
                    style: .standard,
                    alertConfiguration: AlertConfiguration(
                        title: "Folio",
                        body: LocalizedStringResource("Items.Reminders", table: "Notifications"),
                        sound: .named("Alarm-Silent.caf")
                    ),
                    start: group.start
                )
            } catch {
                // The ordinary alerts are already scheduled, including when ActivityKit is full.
                break
            }
        }
    }

    private nonisolated static func replace(_ identifier: String, with group: ReminderActivityPlan.Group?) async {
        guard let activity = ReminderActivity.activities.first(where: { $0.id == identifier }) else { return }
        if let group {
            await activity.update(ActivityContent(state: group, staleDate: nil))
        } else {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }
}
#endif
