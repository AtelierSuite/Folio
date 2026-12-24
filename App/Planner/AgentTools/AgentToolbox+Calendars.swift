import Foundation

extension AgentToolbox {
    func listCalendars() async -> AgentCalendarsResult {
        await calendarStore.loadCalendarsIfNeeded()
        return AgentCalendarsResult(
            now: AgentDate.text(for: now(), hasTime: true, calendar: calendar),
            timeZone: calendar.timeZone.identifier,
            calendars: results(
                for: calendarStore.eventCalendars, defaultIdentifier: calendarStore.defaultEventCalendarIdentifier
            ),
            reminderLists: results(
                for: calendarStore.reminderLists, defaultIdentifier: calendarStore.defaultReminderListIdentifier
            )
        )
    }

    func title(ofCalendar identifier: String) -> String? {
        calendarStore.calendar(withIdentifier: identifier)?.title
    }

    func checkedCalendar(_ identifier: String?, among calendars: [PlannerCalendar]) throws -> String? {
        guard let identifier else { return nil }
        guard calendars.contains(where: { $0.id == identifier }) else {
            throw AgentToolError.invalidArguments("No calendar or list has the ID \(identifier). Use list_calendars.")
        }
        return identifier
    }

    private func results(for calendars: [PlannerCalendar], defaultIdentifier: String?) -> [AgentCalendarResult] {
        calendars.map { calendar in
            AgentCalendarResult(
                id: calendar.id,
                title: calendar.title,
                account: calendar.sourceTitle,
                isReadOnly: calendar.isReadOnly,
                isHidden: !calendarStore.isVisible(calendar),
                isDefault: calendar.id == defaultIdentifier
            )
        }
    }
}
