import Foundation

public struct AssociatedReminders: Sendable {
    public let byEvent: [String: [ReminderItem]]
    public let standalone: [ReminderItem]

    public init(groups: [EventDuplicateGroup], reminders: [ReminderItem]) {
        let starts = Dictionary(grouping: groups.filter { !$0.primary.isAllDay && !$0.primary.isBirthday }) {
            Self.minute($0.primary.startDate)
        }
        var matches: [String: [ReminderItem]] = [:]
        var owners: [String?] = []
        for reminder in reminders {
            guard reminder.hasDueTime, !reminder.isCarriedForward, let due = reminder.dueDate,
                  let candidates = starts[Self.minute(due)], candidates.count == 1,
                  let event = candidates.first else {
                owners.append(nil)
                continue
            }
            owners.append(event.id)
            matches[event.id, default: []].append(reminder)
        }
        let associated = matches.filter { $0.value.count >= 2 }
        byEvent = associated
        standalone = zip(reminders, owners).compactMap { reminder, owner in
            if let owner, associated[owner] != nil { return nil }
            return reminder
        }
    }

    private static func minute(_ date: Date) -> Double {
        floor(date.timeIntervalSinceReferenceDate / 60)
    }

    public static func entries(
        events: [CalendarEvent], reminders: [ReminderItem], calendar: Calendar
    ) -> [TimelineEntry] {
        let groups = EventDuplicateDetector(calendar: calendar).groups(in: events)
        let associations = Self(groups: groups, reminders: reminders)
        return groups.map { group in
            var entry = TimelineEntry(group: group)
            entry.associatedReminderCount = associations.byEvent[group.id]?.count ?? 0
            return entry
        } + associations.standalone.compactMap { TimelineEntry(reminder: $0, calendar: calendar) }
    }
}
