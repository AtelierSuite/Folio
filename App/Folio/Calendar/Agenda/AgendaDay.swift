import Foundation
import Planner

struct AgendaDay: Identifiable {
    let interval: DateInterval
    let eventGroups: [EventDuplicateGroup]
    let reminders: [ReminderItem]
    let associated: [String: [ReminderItem]]

    var events: [CalendarEvent] {
        eventGroups.map(\.primary)
    }

    var id: Date {
        interval.start
    }

    var isEmpty: Bool {
        eventGroups.isEmpty && reminders.isEmpty
    }

    static func upcomingInterval(dayCount: Int, calendar: Calendar = .current) -> DateInterval {
        let start = calendar.startOfDay(for: .now)
        let end = calendar.date(byAdding: .day, value: dayCount, to: start) ?? start
        return DateInterval(start: start, end: end)
    }

    static func days(
        in interval: DateInterval,
        events: [CalendarEvent],
        reminders: [ReminderItem],
        groupsRemindersWithEvents: Bool = true,
        compactsMultiDayEvents: Bool = false,
        calendar: Calendar = .current
    ) -> [AgendaDay] {
        let eventGroups = EventDuplicateDetector(calendar: calendar).groups(in: events)
        let associations = AssociatedReminders(
            groups: eventGroups,
            reminders: reminders,
            enabled: groupsRemindersWithEvents,
            compactsMultiDayEvents: compactsMultiDayEvents,
            calendar: calendar
        )
        var days: [AgendaDay] = []
        var dayStart = interval.start
        while dayStart < interval.end {
            let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? interval.end
            let dayInterval = DateInterval(start: dayStart, end: dayEnd)
            days.append(AgendaDay(
                interval: dayInterval,
                eventGroups: eventGroups.filter { $0.primary.overlaps(dayInterval) && $0.primary.isBirthday }
                    + eventGroups.filter { $0.primary.overlaps(dayInterval) && !$0.primary.isBirthday },
                reminders: associations.standalone.filter { $0.isDue(in: dayInterval) },
                associated: associations.byEvent
            ))
            dayStart = dayEnd
        }
        return days
    }
}
