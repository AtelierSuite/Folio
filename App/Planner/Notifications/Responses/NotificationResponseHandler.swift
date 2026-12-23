import Foundation
import UserNotifications

/// Carries out what the user picked on a delivered alert, then re-plans the pending alerts.
@MainActor
public final class NotificationResponseHandler {
    let snoozes: any NotificationSnoozeClient
    let keeper: any NotificationKeepClient
    let reminders: any ReminderCompleting
    let routing: any NotificationRouting
    let snoozePlanner: NotificationSnoozePlanner
    let replan: @MainActor () async -> Void
    let clock: @Sendable () -> Date
    let snoozeDurations: @Sendable () -> NotificationSnoozeDurations
    let keepsEventAlerts: @Sendable () -> Bool
    let remindRecapLater: @MainActor (String) async -> Void
    let didSnoozeReminder: @MainActor (CalendarItemReference, Date) async -> Void

    public init(
        snoozes: any NotificationSnoozeClient = UserNotificationSnoozeClient(),
        keeper: any NotificationKeepClient = UserNotificationKeepClient(),
        reminders: any ReminderCompleting,
        routing: any NotificationRouting,
        snoozePlanner: NotificationSnoozePlanner = NotificationSnoozePlanner(),
        replan: @escaping @MainActor () async -> Void,
        clock: @escaping @Sendable () -> Date = { .now },
        snoozeDurations: @escaping @Sendable () -> NotificationSnoozeDurations = {
            NotificationSnoozeSettings().durations
        },
        keepsEventAlerts: @escaping @Sendable () -> Bool = { NotificationSettings().keepsEventAlerts },
        remindRecapLater: @escaping @MainActor (String) async -> Void = { _ in },
        didSnoozeReminder: @escaping @MainActor (CalendarItemReference, Date) async -> Void = { _, _ in }
    ) {
        self.snoozes = snoozes
        self.keeper = keeper
        self.reminders = reminders
        self.routing = routing
        self.snoozePlanner = snoozePlanner
        self.replan = replan
        self.clock = clock
        self.snoozeDurations = snoozeDurations
        self.keepsEventAlerts = keepsEventAlerts
        self.remindRecapLater = remindRecapLater
        self.didSnoozeReminder = didSnoozeReminder
    }

    public func handle(actionIdentifier: String, content: UNNotificationContent) async {
        let now = clock()
        let router = NotificationResponseRouter(now: now, snoozeDurations: snoozeDurations())
        guard let outcome = router.outcome(actionIdentifier: actionIdentifier, userInfo: content.userInfo) else {
            return
        }
        switch outcome {
        case .open(let route):
            routing.open(route)
            await keepEventAlert(content, now: now)
        case .snooze(let snooze):
            await schedule(snooze, content: content, now: now)
        case .markDone(let item):
            try? await reminders.completeReminder(item.reference)
            await snoozes.removeSnoozes(withIdentifiers: [NotificationSnooze.identifier(for: item)])
        case .remindRecapLater(let dayKey):
            await remindRecapLater(dayKey)
        }
        await replan()
    }

    private func schedule(_ snooze: NotificationSnooze, content: UNNotificationContent, now: Date) async {
        do {
            try await snoozes.schedule(
                snooze, content: content.restoredForSnooze(), now: now, keepingWithin: snoozePlanner
            )
        } catch {
            return
        }
        if let item = NotificationUserInfo.item(from: content.userInfo),
           let due = NotificationUserInfo.reminder(from: content.userInfo)?.dueDate {
            await didSnoozeReminder(item.reference, due)
        }
    }

    private func keepEventAlert(_ content: UNNotificationContent, now: Date) async {
        guard keepsEventAlerts(),
              let item = NotificationUserInfo.item(from: content.userInfo),
              item.kind == .event,
              let endDate = NotificationUserInfo.endDate(from: content.userInfo),
              endDate > now else { return }
        try? await keeper.keep(content.keptCopy(), identifier: item.keptIdentifier)
    }
}
