import Foundation
import UserNotifications

public protocol RecapNotificationPosting: Sendable {
    func pendingIdentifiers() async -> [String]
    func add(_ request: RecapNotificationRequest) async
    func removePending(_ identifiers: [String])
    func removeDelivered(_ identifiers: [String])
}

public struct UserNotificationRecapPoster: RecapNotificationPosting {
    public init() {}

    public func pendingIdentifiers() async -> [String] {
        await UNUserNotificationCenter.current().pendingNotificationRequests()
            .map(\.identifier)
            .filter { $0.hasPrefix(RecapNotification.identifierPrefix) }
    }

    public func add(_ request: RecapNotificationRequest) async {
        let content = UNMutableNotificationContent()
        content.title = request.title
        content.body = request.body
        content.sound = .default
        content.categoryIdentifier = RecapNotification.categoryIdentifier
        content.threadIdentifier = RecapNotification.categoryIdentifier
        content.userInfo = RecapNotification.userInfo(forDayKey: request.dayKey)
        try? await UNUserNotificationCenter.current().add(UNNotificationRequest(
            identifier: request.identifier, content: content, trigger: trigger(for: request.trigger)
        ))
    }

    public func removePending(_ identifiers: [String]) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    public func removeDelivered(_ identifiers: [String]) {
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: identifiers)
    }

    private func trigger(for trigger: RecapNotificationRequest.Trigger) -> UNNotificationTrigger {
        switch trigger {
        case .date(let date):
            UNCalendarNotificationTrigger(
                dateMatching: Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date),
                repeats: false
            )
        case .delay(let delay):
            UNTimeIntervalNotificationTrigger(timeInterval: max(delay, 1), repeats: false)
        }
    }
}
