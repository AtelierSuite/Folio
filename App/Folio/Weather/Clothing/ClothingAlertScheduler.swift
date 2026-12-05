import Planner
import UserNotifications

/// Schedules a morning notification with today's and tomorrow's clothing guide. Its identifiers sit
/// outside `NotificationIdentifier.prefix`, so the calendar alert replan leaves them alone.
enum ClothingAlertScheduler {
    static let identifierPrefix = "folio.wear."
    private static let daysAhead = 2

    static func reschedule(_ store: WeatherStore, calendar: Calendar = .autoupdatingCurrent, now: Date = .now) async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
            .map(\.identifier)
            .filter { $0.hasPrefix(identifierPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: pending)
        guard ClothingAlertSettings.isEnabled else { return }
        let today = calendar.startOfDay(for: now)
        let days = (0..<daysAhead).compactMap { offset in
            calendar.date(byAdding: .day, value: offset, to: today).flatMap { calendar.dateInterval(of: .day, for: $0) }
        }
        let guides = await store.clothingGuides(for: days, calendar: calendar)
        for day in days {
            guard let guide = guides[day.start],
                  let fireDate = calendar.date(
                      byAdding: .minute, value: ClothingAlertSettings.minutesAfterMidnight, to: day.start
                  ),
                  fireDate > now else { continue }
            let trigger = UNCalendarNotificationTrigger(
                dateMatching: calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate),
                repeats: false
            )
            let request = UNNotificationRequest(
                identifier: identifierPrefix + String(Int(day.start.timeIntervalSince1970)),
                content: content(for: guide),
                trigger: trigger
            )
            try? await center.add(request)
        }
    }

    private static func content(for guide: ClothingGuide) -> UNNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = String(format: String(localized: "Notification.Title", table: "Clothing"), guide.level.title)
        content.body = guide.summary
        content.sound = .default
        content.threadIdentifier = identifierPrefix
        if let attachment = ClothingNotificationAttachment.attachment(for: guide.level) {
            content.attachments = [attachment]
        }
        return content
    }
}
