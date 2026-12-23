import Foundation
import UserNotifications

extension NotificationSnoozeClient {
    func schedule(
        _ snooze: NotificationSnooze,
        content: UNNotificationContent,
        now: Date,
        keepingWithin planner: NotificationSnoozePlanner
    ) async throws {
        let overflow = planner.identifiersToRemove(pending: await pendingSnoozes(), adding: snooze)
        await removeSnoozes(withIdentifiers: overflow)
        try await schedule(snooze, content: content, now: now)
    }
}
