import Foundation
import UserNotifications

extension RecapNotification {
    static func category() -> UNNotificationCategory {
        UNNotificationCategory(
            identifier: categoryIdentifier,
            actions: [
                UNNotificationAction(
                    identifier: laterActionIdentifier,
                    title: String(localized: "Notification.Later", table: "Recap", bundle: #bundle),
                    options: [],
                    icon: UNNotificationActionIcon(systemImageName: "clock")
                )
            ],
            intentIdentifiers: [],
            options: []
        )
    }
}
