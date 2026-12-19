import Foundation

public enum RecapNotificationText {
    public static var firstEvent: String {
        String(localized: "Notification.First", table: "Recap", bundle: #bundle)
    }

    static func title(isArrival: Bool) -> String {
        isArrival
            ? String(localized: "Notification.ArrivalTitle", table: "Recap", bundle: #bundle)
            : String(localized: "Notification.Title", table: "Recap", bundle: #bundle)
    }

    public static func completed(_ count: Int) -> String {
        String(localized: "Notification.Completed \(count)", table: "Recap", bundle: #bundle)
    }

    public static func open(_ count: Int) -> String {
        String(localized: "Notification.OpenReminders \(count)", table: "Recap", bundle: #bundle)
    }

    public static func events(_ count: Int) -> String {
        String(localized: "Notification.Events \(count)", table: "Recap", bundle: #bundle)
    }

    static func body(for recap: RecapDay) -> String {
        var parts: [String] = []
        if !recap.completedReminders.isEmpty { parts.append(completed(recap.completedReminders.count)) }
        if !recap.openReminders.isEmpty { parts.append(open(recap.openReminders.count)) }
        if !recap.events.isEmpty { parts.append(events(recap.events.count)) }
        return parts.joined(separator: " · ")
    }
}
