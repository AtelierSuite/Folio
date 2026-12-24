import Foundation

struct AgentEventResult: Encodable {
    let id: String
    let title: String
    let start: String
    let end: String
    let isAllDay: Bool
    let calendarId: String
    let calendar: String?
    let location: String?
    let isRecurring: Bool
    let isReadOnly: Bool

    init(_ event: CalendarEvent, calendarTitle: String?, calendar: Calendar) {
        let lastMoment = event.isAllDay
            ? max(event.scheduledEndDate.addingTimeInterval(-1), event.scheduledStartDate)
            : event.scheduledEndDate
        id = AgentEventIdentifier(event).text
        title = event.title
        start = AgentDate.text(for: event.scheduledStartDate, hasTime: !event.isAllDay, calendar: calendar)
        end = AgentDate.text(for: lastMoment, hasTime: !event.isAllDay, calendar: calendar)
        isAllDay = event.isAllDay
        calendarId = event.calendarIdentifier
        self.calendar = calendarTitle
        location = event.location
        isRecurring = event.isRecurring
        isReadOnly = event.isReadOnly
    }
}

struct AgentEventDetailResult: Encodable {
    let event: AgentEventResult
    let notes: String?
    let url: String?
    let meetingLink: String?
    let attendees: [String]
    let linkedNoteId: String?
}
