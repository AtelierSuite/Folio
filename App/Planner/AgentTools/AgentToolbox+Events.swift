import Foundation

extension AgentToolbox {
    private static let longestRange: TimeInterval = 367 * 86_400

    private var eventActions: EventIntentActions {
        EventIntentActions(store: calendarStore, calendar: calendar, staysInCalendar: true)
    }

    private var eventLookup: EventLookup {
        EventLookup(source: calendarStore.source, visibilityStorage: visibilityStorage, calendar: calendar)
    }

    func listEvents(_ arguments: AgentToolArguments) async throws -> AgentListResult<AgentEventResult> {
        try await prepareForEvents()
        let calendarIdentifier = try checkedCalendar(
            arguments.string("calendar_id"), among: calendarStore.eventCalendars
        )
        let query = arguments.string("query")
        let events = await eventLookup.visibleEvents(in: try eventRange(arguments, isSearching: query != nil))
            .filter { calendarIdentifier == nil || $0.calendarIdentifier == calendarIdentifier }
            .filter { Self.matches(query, in: [$0.title, $0.location]) }
        return AgentListResult(events, limit: arguments.integer("limit"), result)
    }

    func getEvent(_ arguments: AgentToolArguments) async throws -> AgentEventDetailResult {
        let event = try await event(arguments)
        await notesLibrary.start()
        return AgentEventDetailResult(
            event: result(for: event),
            notes: event.notes,
            url: event.url?.absoluteString,
            meetingLink: event.meetingLink?.url.absoluteString,
            attendees: event.attendees.compactMap(\.name),
            linkedNoteId: notesLibrary.linkedNote(for: event)?.file.relativePath
        )
    }

    func createEvent(_ arguments: AgentToolArguments) async throws -> AgentEventResult {
        try await prepareForEvents()
        let start = try AgentDate(try arguments.requiredString("start"), calendar: calendar)
        let end = try arguments.date("end", calendar: calendar)
        try requireSameForm([end], isAllDay: !start.hasTime)
        let request = NewEventRequest(
            title: try arguments.requiredString("title"),
            startDate: start.date,
            endDate: try checkedEnd(end, after: start.date),
            isAllDay: !start.hasTime,
            calendarIdentifier: try checkedCalendar(
                arguments.string("calendar_id"), among: calendarStore.eventCalendars
            ),
            location: arguments.string("location"),
            notes: arguments.string("notes")
        )
        return result(for: try await eventActions.createEvent(request))
    }

    func updateEvent(_ arguments: AgentToolArguments) async throws -> AgentEventResult {
        let event = try await event(arguments)
        let start = try arguments.date("start", calendar: calendar)
        let end = try arguments.date("end", calendar: calendar)
        try requireSameForm([start, end], isAllDay: event.isAllDay)
        let changes = EventChanges(
            title: arguments.string("title"),
            startDate: start?.date,
            endDate: try checkedEnd(end, after: start?.date ?? event.scheduledStartDate),
            calendarIdentifier: try checkedCalendar(
                arguments.string("calendar_id"), among: calendarStore.eventCalendars
            ),
            location: arguments.string("location"),
            notes: arguments.string("notes")
        )
        return result(for: try await eventActions.editEvent(EventEntity(event), with: changes))
    }

    func deleteEvent(_ arguments: AgentToolArguments) async throws -> AgentDeletionResult {
        let event = try await event(arguments)
        try await eventActions.deleteEvent(EventEntity(event))
        return AgentDeletionResult(deleted: event.title)
    }

    func event(_ arguments: AgentToolArguments) async throws -> CalendarEvent {
        try await prepareForEvents()
        let identifier = try AgentEventIdentifier(try arguments.requiredString("event_id"))
        let nearby = DateInterval(start: identifier.startDate.addingTimeInterval(-86_400), duration: 2 * 86_400)
        let copies = await calendarStore.source.events(in: nearby).filter {
            $0.reference.storageKey == identifier.storageKey
        }
        if let exact = copies.first(where: { $0.calendarIdentifier == identifier.calendarIdentifier }) {
            return exact
        }
        guard let event = await eventLookup.events(
            withIdentifiers: [identifier.storageKey], now: identifier.startDate, in: identifier.calendarIdentifier
        ).first else {
            throw PlannerIntentError.eventNotFound
        }
        return event
    }

    private func prepareForEvents() async throws {
        guard calendarStore.eventAuthorization.allowsReading else { throw PlannerIntentError.noCalendarAccess }
        await calendarStore.loadCalendarsIfNeeded()
    }

    private func result(for event: CalendarEvent) -> AgentEventResult {
        AgentEventResult(event, calendarTitle: title(ofCalendar: event.calendarIdentifier), calendar: calendar)
    }

    private func eventRange(_ arguments: AgentToolArguments, isSearching: Bool) throws -> DateInterval {
        let today = calendar.startOfDay(for: now())
        let start = try arguments.date("start", calendar: calendar)?.date
            ?? day(isSearching ? -30 : 0, after: today)
        let end = try arguments.date("end", calendar: calendar)?.inclusiveEnd(calendar: calendar)
            ?? (isSearching ? max(day(180, after: today), day(7, after: start)) : day(7, after: start))
        guard end > start else { throw AgentToolError.invalidArguments("end must be after start.") }
        guard end.timeIntervalSince(start) <= Self.longestRange else {
            throw AgentToolError.invalidArguments("The range is longer than 366 days. Give a closer start and end.")
        }
        return DateInterval(start: start, end: end)
    }

    private func day(_ offset: Int, after date: Date) -> Date {
        calendar.date(byAdding: .day, value: offset, to: date) ?? date
    }

    private func checkedEnd(_ end: AgentDate?, after start: Date) throws -> Date? {
        guard let end else { return nil }
        let endDate = end.inclusiveEnd(calendar: calendar)
        guard endDate >= start, end.hasTime || endDate > start else { throw PlannerIntentError.invalidDates }
        return endDate
    }

    private func requireSameForm(_ dates: [AgentDate?], isAllDay: Bool) throws {
        guard dates.compactMap(\.self).allSatisfy({ $0.hasTime != isAllDay }) else {
            throw AgentToolError.invalidArguments(
                isAllDay ? "All-day events take days without a time." : "Give a time with the day, yyyy-MM-ddTHH:mm."
            )
        }
    }
}
