#if os(iOS)
import ActivityKit
import Foundation

public struct ReminderActivityAttributes: ActivityAttributes {
    public typealias ContentState = ReminderActivityPlan.Group

    public let sound: NotificationSound?

    public init(sound: NotificationSound) {
        self.sound = sound
    }

    @MainActor
    static func removeCompleted(_ identifier: String) async {
        for activity in Activity<Self>.activities {
            var group = activity.content.state
            guard group.entries.contains(where: { $0.id == identifier }) else { continue }
            group.entries.removeAll { $0.id == identifier }
            await replace(activity.id, with: await refreshed(group, removing: identifier))
        }
    }

    /// An early alert can be snoozed before the reminder is due, which leaves its place in the activity alone.
    @MainActor
    public static func removeSnoozed(_ identifier: String, due: Date, now: Date = .now) async {
        guard due <= now else { return }
        for activity in Activity<Self>.activities {
            var group = activity.content.state
            guard group.covers(due),
                  group.overflow > 0 || group.entries.contains(where: { $0.id == identifier }) else { continue }
            group.entries.removeAll { $0.id == identifier }
            group.snoozed[identifier] = due
            await replace(activity.id, with: await refreshed(group, removing: identifier))
        }
    }

    @MainActor
    private static func refreshed(
        _ group: ReminderActivityPlan.Group,
        removing identifier: String
    ) async -> ReminderActivityPlan.Group {
        guard group.overflow > 0 else { return group }
        let hidden = CalendarVisibilityStorage().hiddenCalendarIdentifiers
        let resolver = NotificationStyleResolver(capabilities: .current)
        let reminders = await EventKitDataSource.shared.incompleteReminders()
            .filter {
                $0.id != identifier && !hidden.contains($0.listIdentifier)
                    && resolver.style(for: $0.reference) == .interactive
            }
        let plan = ReminderActivityPlan(
            reminders: reminders,
            now: group.start,
            activeStarts: [group.start],
            snoozed: group.snoozed,
            snoozeMinutes: group.snoozeMinutes
        )
        guard let refreshed = plan.groups.first, refreshed.start == group.start else { return group }
        return refreshed
    }

    private nonisolated static func replace(_ identifier: String, with group: ReminderActivityPlan.Group) async {
        guard let activity = Activity<Self>.activities.first(where: { $0.id == identifier }) else { return }
        if group.entries.isEmpty {
            await activity.end(nil, dismissalPolicy: .immediate)
        } else {
            await activity.update(ActivityContent(state: group, staleDate: nil))
        }
    }
}
#endif
