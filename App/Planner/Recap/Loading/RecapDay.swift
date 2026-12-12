import Foundation

/// What a day's recap goes over: the day's events, the reminders still open by its end and those finished
/// during it.
public struct RecapDay: Sendable, Hashable {
    public let day: DateInterval
    public let events: [CalendarEvent]
    public let openReminders: [ReminderItem]
    public let completedReminders: [ReminderItem]

    public init(
        day: DateInterval,
        events: [CalendarEvent] = [],
        openReminders: [ReminderItem] = [],
        completedReminders: [ReminderItem] = []
    ) {
        self.day = day
        self.events = events
        self.openReminders = openReminders
        self.completedReminders = completedReminders
    }

    public var reminderCount: Int {
        openReminders.count + completedReminders.count
    }

    /// Nothing happened and nothing is left to do, so there's nothing to prompt for.
    public var isQuiet: Bool {
        events.isEmpty && reminderCount == 0
    }
}
