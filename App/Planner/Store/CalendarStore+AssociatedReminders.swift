import Foundation

extension CalendarStore {
    public func associatedReminders(
        for event: CalendarEvent,
        compactsMultiDayEvents: Bool = false,
        calendar: Calendar = .current
    ) async -> [ReminderItem] {
        guard groupsRemindersWithEvents, reminderAuthorization.allowsReading, !event.isAllDay, !event.isBirthday,
              let day = calendar.dateInterval(of: .day, for: event.startDate) else { return [] }
        let span = DateInterval(start: day.start, end: max(day.end, event.endDate.addingTimeInterval(1)))
        let reminders = await backgroundReminders(in: span, calendar: calendar)
        guard !reminders.isEmpty else { return [] }
        let groups = EventDuplicateDetector(calendar: calendar).groups(in: await backgroundEvents(in: span))
        guard let group = groups.first(where: { $0.events.contains { $0.id == event.id } }) else { return [] }
        let associations = AssociatedReminders(
            groups: groups,
            reminders: reminders,
            compactsMultiDayEvents: compactsMultiDayEvents,
            calendar: calendar
        )
        return associations.byEvent[group.id] ?? []
    }
}
