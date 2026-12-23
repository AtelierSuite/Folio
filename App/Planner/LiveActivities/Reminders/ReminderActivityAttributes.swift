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
            if group.overflow > 0 {
                let hidden = CalendarVisibilityStorage().hiddenCalendarIdentifiers
                let resolver = NotificationStyleResolver(capabilities: .current)
                let reminders = await EventKitDataSource.shared.incompleteReminders()
                    .filter {
                        $0.id != identifier && !hidden.contains($0.listIdentifier)
                            && resolver.style(for: $0.reference) == .interactive
                    }
                let plan = ReminderActivityPlan(reminders: reminders, now: group.start, activeStarts: [group.start])
                if let refreshed = plan.groups.first, refreshed.start == group.start {
                    group = refreshed
                }
            }
            if group.entries.isEmpty {
                await activity.end(nil, dismissalPolicy: .immediate)
            } else {
                await activity.update(ActivityContent(state: group, staleDate: nil))
            }
        }
    }
}
#endif
