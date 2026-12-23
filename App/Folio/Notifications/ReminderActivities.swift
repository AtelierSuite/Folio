#if os(iOS)
import ActivityKit
import Planner
import UIKit

@MainActor
enum ReminderActivities {
    private typealias ReminderActivity = Activity<ReminderActivityAttributes>

    static func reconcile(_ reminders: [ReminderItem]) async -> [String: Date] {
        let existing = ReminderActivity.activities
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            for activity in existing {
                await replace(activity.id, with: nil)
            }
            return [:]
        }
        let active = existing.filter { $0.activityState == .active || $0.activityState == .stale }
        let now = Date.now
        let plan = ReminderActivityPlan(
            reminders: reminders,
            now: now,
            activeStarts: active.map { $0.content.state.start },
            snoozed: active.reduce(into: [:]) { $0.merge($1.content.state.snoozed) { _, new in new } },
            snoozeMinutes: NotificationSnoozeSettings().durations.shortMinutes
        )
        let canRequest = UIApplication.shared.applicationState == .active
        var missing = plan.groups
        var alerted: [String: Date] = [:]
        for activity in existing {
            let previous = activity.content.state
            guard let index = missing.firstIndex(where: { $0.start == previous.start }) else {
                await replace(activity.id, with: nil)
                continue
            }
            // An alert's sound is fixed when the activity is requested, so a new sound needs a new request.
            if canRequest, activity.activityState == .pending, previous.start > .now,
               activity.attributes.sound != sound(for: missing[index], in: reminders) {
                await replace(activity.id, with: nil)
                continue
            }
            let group = missing.remove(at: index)
            if group != previous {
                await replace(activity.id, with: group)
            }
            if activity.activityState == .pending {
                alerted.merge(group.alertedDueDates) { first, _ in first }
            }
        }
        guard canRequest else { return alerted }
        for group in missing where group.start > .now {
            do {
                try request(group, sound: sound(for: group, in: reminders))
                alerted.merge(group.alertedDueDates) { first, _ in first }
            } catch {
                // Reminders left out here, such as when ActivityKit is full, get ordinary notifications instead.
                break
            }
        }
        return alerted
    }

    private static func request(_ group: ReminderActivityPlan.Group, sound: NotificationSound) throws {
        _ = try ReminderActivity.request(
            attributes: ReminderActivityAttributes(sound: sound),
            content: ActivityContent(state: group, staleDate: nil),
            pushType: nil,
            style: .standard,
            alertConfiguration: AlertConfiguration(
                title: "Folio",
                body: LocalizedStringResource("Items.Reminders", table: "Notifications"),
                sound: alertSound(for: sound)
            ),
            start: group.start
        )
    }

    private static func sound(
        for group: ReminderActivityPlan.Group,
        in reminders: [ReminderItem]
    ) -> NotificationSound {
        let first = reminders.first { $0.id == group.entries.first?.id }
        return NotificationSoundSettings().resolvedSound(for: .reminder, calendarIdentifier: first?.listIdentifier)
    }

    private static func alertSound(for sound: NotificationSound) -> AlertConfiguration.AlertSound {
        if sound == .silent { return .named("Alarm-Silent.caf") }
        return sound.fileName.map(AlertConfiguration.AlertSound.named) ?? .default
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
