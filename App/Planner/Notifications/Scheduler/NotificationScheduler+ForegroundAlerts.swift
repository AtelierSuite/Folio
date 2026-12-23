import Foundation

extension NotificationScheduler {
    /// While its own app is on screen, iOS plays an activity's sound but hides its alert, so Folio posts a silent one.
    func scheduleForegroundAlerts(for notifications: [PlannedNotification]) {
        foregroundAlerts?.cancel()
        let now = clock()
        awaitedForegroundAlerts = awaitedForegroundAlerts.filter { $0.fireDate <= now } + notifications
        guard !awaitedForegroundAlerts.isEmpty else { return }
        foregroundAlerts = Task { [weak self, clock] in
            while let fireDate = self?.awaitedForegroundAlerts.first?.fireDate {
                try? await Task.sleep(for: .seconds(max(0, fireDate.timeIntervalSince(clock()) - 1)))
                guard !Task.isCancelled else { return }
                await self?.postNextForegroundAlert()
            }
        }
    }

    private func postNextForegroundAlert() async {
        let notification = awaitedForegroundAlerts.removeFirst()
        // The app may have been suspended past the due date, when the activity has already alerted.
        guard isAppActive(), clock().timeIntervalSince(notification.fireDate) < 10 else { return }
        let alert = PlannedNotification(
            notification.candidate, style: notification.style, sound: notification.sound, isBannerOnly: true
        )
        postedForegroundAlertIdentifiers.insert(alert.id)
        try? await center.add(alert)
    }
}
