import Foundation
import UserNotifications

public struct NotificationResponseRouter: Sendable {
    public var now: Date
    public var snoozeDurations: NotificationSnoozeDurations

    public init(now: Date, snoozeDurations: NotificationSnoozeDurations = .standard) {
        self.now = now
        self.snoozeDurations = snoozeDurations
    }

    public func outcome(actionIdentifier: String, userInfo: [AnyHashable: Any]) -> NotificationResponseOutcome? {
        if let dayKey = RecapNotification.dayKey(from: userInfo) {
            return recapOutcome(actionIdentifier: actionIdentifier, dayKey: dayKey)
        }
        if NotificationUserInfo.medication(from: userInfo) != nil {
            return actionIdentifier == UNNotificationDefaultActionIdentifier ? .open(.url(HealthApp.browseURL)) : nil
        }
        guard let item = NotificationUserInfo.item(from: userInfo) else { return nil }
        let meeting = NotificationUserInfo.meeting(from: userInfo)
        if actionIdentifier == UNNotificationDefaultActionIdentifier {
            let joinableURL = meeting.flatMap { $0.isJoinable(at: now) ? $0.link.url : nil }
            return .open(.item(item.destination, meetingURL: joinableURL))
        }
        guard let action = NotificationAction(rawValue: actionIdentifier) else { return nil }
        return outcome(for: action, item: item, meeting: meeting, place: NotificationUserInfo.place(from: userInfo))
    }

    private func recapOutcome(actionIdentifier: String, dayKey: String) -> NotificationResponseOutcome? {
        switch actionIdentifier {
        case UNNotificationDefaultActionIdentifier, RecapNotification.openActionIdentifier:
            DailyNoteNaming.date(forDayKey: dayKey).map { .open(.item(.recap($0), meetingURL: nil)) }
        case RecapNotification.laterActionIdentifier:
            .remindRecapLater(dayKey: dayKey)
        default:
            nil
        }
    }

    private func outcome(
        for action: NotificationAction,
        item: NotificationItem,
        meeting: NotificationMeeting?,
        place: NotificationPlace?
    ) -> NotificationResponseOutcome? {
        switch action {
        case .joinMeeting:
            return .open(meeting.map { .url($0.link.url) } ?? .item(item.destination, meetingURL: nil))
        case .directions:
            return .open(place?.directionsURL().map(NotificationRoute.url) ?? .item(item.destination, meetingURL: nil))
        case .markDone:
            return item.kind == .reminder ? .markDone(item) : nil
        case .snoozeShort, .snoozeLong:
            let duration = action.snoozeDuration(in: snoozeDurations) ?? 0
            return .snooze(NotificationSnooze(item: item, fireDate: now.addingTimeInterval(duration)))
        case .openNote:
            switch item.kind {
            case .event: return .open(.note(.event(item.reference, date: item.date)))
            case .reminder: return .open(.note(.dailyNote(item.date)))
            }
        }
    }
}
