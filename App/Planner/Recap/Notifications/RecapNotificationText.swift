import Foundation

enum RecapNotificationText {
    static func title(isArrival: Bool) -> String {
        isArrival
            ? String(localized: "Notification.ArrivalTitle", table: "Recap", bundle: #bundle)
            : String(localized: "Notification.Title", table: "Recap", bundle: #bundle)
    }

    static func body(for recap: RecapDay) -> String {
        var parts: [String] = []
        if !recap.openReminders.isEmpty {
            parts.append(String(
                localized: "Notification.OpenReminders \(recap.openReminders.count)", table: "Recap", bundle: #bundle
            ))
        }
        if !recap.completedReminders.isEmpty {
            parts.append(String(
                localized: "Notification.Completed \(recap.completedReminders.count)", table: "Recap", bundle: #bundle
            ))
        }
        if !recap.events.isEmpty {
            parts.append(String(
                localized: "Notification.Events \(recap.events.count)", table: "Recap", bundle: #bundle
            ))
        }
        return parts.joined(separator: " · ")
    }
}
