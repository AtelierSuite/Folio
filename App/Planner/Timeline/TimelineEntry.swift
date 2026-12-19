import Foundation

public struct TimelineEntry: Sendable, Hashable, Identifiable {
    public let id: String
    public var title: String
    public var start: Date
    public var end: Date
    public var isAllDay: Bool
    /// `nil` makes the entry floating: its wall clock time (read in the engine's
    /// `floatingSourceTimeZone`) is kept in whatever time zone the timeline shows.
    public var timeZone: TimeZone?
    public var color: TimelineColor
    public var isReadOnly: Bool
    public var kind: TimelineEntryKind
    public var location: String?
    public var hasLink: Bool
    public var meetingLink: MeetingLink?
    public var isCompleted: Bool
    public var isOverdue: Bool
    public var invitationStyle: InvitationCardStyle
    public internal(set) var eventReference: CalendarItemReference?
    public internal(set) var reminderPriority: ReminderPriority = .none
    public var associatedReminderCount = 0
    public var duplicateCount: Int
    public var isBirthday: Bool
    public var isTentativeHold: Bool

    public init(
        id: String,
        title: String,
        start: Date,
        end: Date,
        isAllDay: Bool = false,
        timeZone: TimeZone?,
        color: TimelineColor,
        isReadOnly: Bool = false,
        kind: TimelineEntryKind = .event,
        location: String? = nil,
        hasLink: Bool = false,
        meetingLink: MeetingLink? = nil,
        isCompleted: Bool = false,
        isOverdue: Bool = false,
        invitationStyle: InvitationCardStyle = .standard,
        duplicateCount: Int = 1,
        isBirthday: Bool = false,
        isTentativeHold: Bool = false
    ) {
        self.id = id
        self.title = title
        self.start = start
        self.end = end
        self.isAllDay = isAllDay
        self.timeZone = timeZone
        self.color = color
        self.isReadOnly = isReadOnly
        self.kind = kind
        self.location = location
        self.hasLink = hasLink
        self.meetingLink = meetingLink
        self.isCompleted = isCompleted
        self.isOverdue = isOverdue
        self.invitationStyle = invitationStyle
        self.duplicateCount = duplicateCount
        self.isBirthday = isBirthday
        self.isTentativeHold = isTentativeHold
    }

    public var hasDuplicates: Bool {
        duplicateCount > 1
    }

    public var hasMeetingLink: Bool {
        meetingLink != nil
    }

    public var isFloating: Bool {
        timeZone == nil
    }
}
