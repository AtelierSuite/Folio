import Foundation

extension NotificationScheduler {
    func dismissCompletedReminderNotifications() async {
        guard source.authorizationStatus(for: .reminder).allowsReading else { return }
        let delivered = await center.deliveredReminderReferences()
        let snoozed = await center.snoozedReminderReferences()
        guard !delivered.isEmpty || !snoozed.isEmpty else { return }
        let incomplete = await source.incompleteReminders()
        await center.removeDelivered(
            withIdentifiers: StaleReminderAlerts.identifiers(among: delivered, incomplete: incomplete)
        )
        await center.removePending(
            withIdentifiers: StaleReminderAlerts.identifiers(among: snoozed, incomplete: incomplete)
        )
    }
}
