import Foundation
import UserNotifications

/// Snoozes a reminder that alerted without a notification, by scheduling the one it would have had.
struct ReminderSnoozer {
    var source: any CalendarDataSource = EventKitDataSource.shared
    var snoozes: any NotificationSnoozeClient = UserNotificationSnoozeClient()
    var planner = NotificationPlanner(
        styleResolver: { _ in .timeSensitive },
        soundResolver: NotificationSoundSettings().resolvedSound(for:)
    )
    var now = Date.now

    /// Returns the due date the reminder was snoozed at, or nil when it is gone, done or rescheduled.
    func snooze(reminderIdentifier: String, due: Date, minutes: Int) async throws -> Date? {
        let reminder = await source.incompleteReminders().first { $0.id == reminderIdentifier }
        guard let reminder, let currentDue = reminder.dueDate,
              abs(currentDue.timeIntervalSince(due)) < 1,
              let notification = planner.reminderNotifications([reminder], after: currentDue.addingTimeInterval(-1))
                .first(where: { $0.fireDate == currentDue }) else { return nil }
        let item = NotificationItem(kind: .reminder, reference: reminder.reference, fireDate: currentDue)
        try await snoozes.schedule(
            NotificationSnooze(item: item, fireDate: now.addingTimeInterval(TimeInterval(minutes * 60))),
            content: .make(notification),
            now: now,
            keepingWithin: NotificationSnoozePlanner()
        )
        return currentDue
    }
}
