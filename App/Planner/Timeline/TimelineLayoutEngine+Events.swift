import Foundation

public struct TimelineContents: Sendable, Equatable {
    public let entries: [TimelineEntry]
    public let layout: TimelineLayout
}

extension TimelineLayoutEngine {
    /// Merges duplicate events into one entry each and lays them out with `otherEntries`, off the main actor.
    @concurrent
    public func contents(
        events: [CalendarEvent], reminders: [ReminderItem] = [], otherEntries: [TimelineEntry] = []
    ) async -> TimelineContents {
        let entries = AssociatedReminders.entries(events: events, reminders: reminders, calendar: days.calendar)
            + otherEntries
        return TimelineContents(entries: entries, layout: layout(entries))
    }
}
