import Foundation
import UserNotifications

extension RecapNotification {
    static func category() -> UNNotificationCategory {
        UNNotificationCategory(
            identifier: categoryIdentifier,
            actions: [
                UNNotificationAction(
                    identifier: openActionIdentifier,
                    title: String(localized: "Notification.Open", table: "Recap", bundle: #bundle),
                    options: .foreground,
                    icon: UNNotificationActionIcon(systemImageName: "calendar")
                ),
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
