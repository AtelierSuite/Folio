import Foundation

public struct PlannedNotification: Identifiable, Sendable, Hashable {
    public let id: String
    public let fireDate: Date
    public let endDate: Date?
    public let kind: CalendarItemKind
    public let reference: CalendarItemReference
    public let content: NotificationContent
    public let meeting: NotificationMeeting?
    public let place: NotificationPlace?
    /// The first image in the event's linked note, shown as the alert's thumbnail.
    public let imageURL: URL?
    public let isBirthday: Bool
    public let category: NotificationCategory
    public let style: NotificationAlertStyle
    public let sound: NotificationSound
    public let color: PlannerColor?
    /// Accompanies an activity that already plays the sound, so it is silent and stays out of Notification Center.
    public let isBannerOnly: Bool

    public init(
        _ candidate: NotificationCandidate,
        style: NotificationAlertStyle = .standard,
        sound: NotificationSound = .system,
        isBannerOnly: Bool = false
    ) {
        let category = NotificationCategory(
            candidate.kind, hasMeeting: candidate.meeting != nil, hasPlace: candidate.place != nil
        )
        self.id = NotificationIdentifier.make(for: candidate, category: category, style: style, sound: sound)
        self.fireDate = candidate.fireDate
        self.endDate = candidate.endDate
        self.kind = candidate.kind
        self.reference = candidate.reference
        self.content = candidate.content
        self.meeting = candidate.meeting
        self.place = candidate.place
        self.imageURL = candidate.imageURL
        self.isBirthday = candidate.isBirthday
        self.category = category
        self.style = style
        self.sound = sound
        self.color = candidate.color
        self.isBannerOnly = isBannerOnly
    }

    public var categoryIdentifier: String {
        category.identifier(joining: meeting?.link.provider)
    }
}
