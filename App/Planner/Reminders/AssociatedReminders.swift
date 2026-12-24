import Foundation

public struct AssociatedReminders: Sendable {
    public let byEvent: [String: [ReminderItem]]
    public let standalone: [ReminderItem]

    public init(
        groups: [EventDuplicateGroup],
        reminders: [ReminderItem],
        enabled: Bool = true,
        compactsMultiDayEvents: Bool = false,
        calendar: Calendar = .current,
        floatingSourceTimeZone: TimeZone = .current
    ) {
        guard enabled else {
            byEvent = [:]
            standalone = reminders
            return
        }
        let resolver = TimelineEntryResolver(calendar: calendar, floatingSourceTimeZone: floatingSourceTimeZone)
        let events = groups.map(\.primary).filter { event in
            guard !event.isAllDay, !event.isBirthday else { return false }
            return !compactsMultiDayEvents || !resolver.spansFullDay(TimelineEntry(event: event))
        }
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
                return event.endDate < due
            }
            let starting = active.filter { Self.minute($0.startDate) == Self.minute(due) }
            let ending = active.filter { $0.endDate == due }
            let candidates = [starting, ending, active].first { !$0.isEmpty } ?? []
            if candidates.count == 1 { owners[due] = candidates.first?.id }
        }
        var matches: [String: [ReminderItem]] = [:]
        var unmatched: [ReminderItem] = []
        for reminder in reminders {
            if reminder.hasDueTime, !reminder.isCarriedForward, let due = reminder.dueDate,
               let identifier = owners[due] {
                matches[identifier, default: []].append(reminder)
            } else {
                unmatched.append(reminder)
            }
        }
        byEvent = matches
        standalone = unmatched
    }

    private static func minute(_ date: Date) -> Double {
        floor(date.timeIntervalSinceReferenceDate / 60)
    }

    public static func entries(
        events: [CalendarEvent],
        reminders: [ReminderItem],
        calendar: Calendar,
        grouping: Bool = true,
        compactsMultiDayEvents: Bool = false,
        floatingSourceTimeZone: TimeZone = .current
    ) -> [TimelineEntry] {
        let groups = EventDuplicateDetector(calendar: calendar).groups(in: events)
        let associations = Self(
            groups: groups,
            reminders: reminders,
            enabled: grouping,
            compactsMultiDayEvents: compactsMultiDayEvents,
            calendar: calendar,
            floatingSourceTimeZone: floatingSourceTimeZone
        )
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
