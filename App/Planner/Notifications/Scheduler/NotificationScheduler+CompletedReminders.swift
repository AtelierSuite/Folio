import Foundation

extension NotificationScheduler {
    func dismissCompletedReminderNotifications() async {
        guard source.authorizationStatus(for: .reminder).allowsReading else { return }
        let delivered = await center.deliveredReminderReferences()
        guard !delivered.isEmpty else { return }
        let incomplete = await source.incompleteReminders()
        let stale = StaleReminderAlerts.identifiers(delivered: delivered, incomplete: incomplete)
        await center.removeDelivered(withIdentifiers: stale)
    }
}
