import Foundation

public struct AssociatedReminders: Sendable {
    public let byEvent: [String: [ReminderItem]]
    public let standalone: [ReminderItem]

    public init(groups: [EventDuplicateGroup], reminders: [ReminderItem], enabled: Bool = true) {
        guard enabled else {
            byEvent = [:]
            standalone = reminders
            return
        }
        let events = groups.map(\.primary).filter { !$0.isAllDay && !$0.isBirthday }
            .sorted { $0.startDate < $1.startDate }
        let dueDates = reminders.compactMap { reminder in
            reminder.hasDueTime && !reminder.isCarriedForward ? reminder.dueDate : nil
        }
        var pending = events[...]
        var active: [CalendarEvent] = []
        var owners: [Date: String] = [:]
        for due in Set(dueDates).sorted() {
            while let next = pending.first, Self.minute(next.startDate) <= Self.minute(due) {
                active.append(next)
                pending.removeFirst()
            }
            active.removeAll { event in
                if event.startDate == event.endDate { return Self.minute(event.startDate) != Self.minute(due) }
                return event.endDate <= due
            }
            let starting = active.filter { Self.minute($0.startDate) == Self.minute(due) }
            let candidates = starting.isEmpty ? active : starting
            if candidates.count == 1 { owners[due] = candidates.first?.id }
        }
        func owner(of reminder: ReminderItem) -> String? {
            guard reminder.hasDueTime, !reminder.isCarriedForward, let due = reminder.dueDate else { return nil }
            return owners[due]
        }
        var matches: [String: [ReminderItem]] = [:]
        for reminder in reminders {
            if let identifier = owner(of: reminder) {
                matches[identifier, default: []].append(reminder)
            }
        }
        let associated = matches.filter { $0.value.count >= 2 }
        byEvent = associated
        standalone = reminders.filter { reminder in
            guard let identifier = owner(of: reminder) else { return true }
            return associated[identifier] == nil
        }
    }

    private static func minute(_ date: Date) -> Double {
        floor(date.timeIntervalSinceReferenceDate / 60)
    }

    public static func entries(
        events: [CalendarEvent], reminders: [ReminderItem], calendar: Calendar, grouping: Bool = true
    ) -> [TimelineEntry] {
        let groups = EventDuplicateDetector(calendar: calendar).groups(in: events)
        let associations = Self(groups: groups, reminders: reminders, enabled: grouping)
        return groups.map { group in
            var entry = TimelineEntry(group: group)
            let matches = associations.byEvent[group.id] ?? []
            entry.associatedReminderCount = matches.count
            entry.reminderPriority = matches.lazy.filter { !$0.isCompleted }
                .map { ReminderPriority(eventKitPriority: $0.priority) }
                .filter { $0 != .none }
                .min { $0.rawValue < $1.rawValue } ?? .none
            return entry
        } + associations.standalone.compactMap { TimelineEntry(reminder: $0, calendar: calendar) }
    }
}
