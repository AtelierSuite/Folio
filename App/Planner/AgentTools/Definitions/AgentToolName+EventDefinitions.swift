import Foundation

extension AgentToolName {
    private static let eventIdentifier = AgentToolParameter.required("event_id", "Event ID from list_events.")

    static let listEventsDefinition = AgentToolDefinition(
        "List Events",
        """
        List events in the calendars the user shows, in start order. Ranges can span at most 366 days. \
        Use get_event for notes, links and attendees.
        """,
        effect: .reads,
        parameters: [
            .optional("start", "First day or time to include. Default today, or 30 days ago with a query."),
            .optional("end", "Last day (inclusive) or time. Default 7 days from start, or 180 days with a query."),
            .optional("query", "Only events whose title or location contains all of these words."),
            .optional("calendar_id", "Only events in this calendar."),
            .limit
        ]
    )

    static let getEventDefinition = AgentToolDefinition(
        "Get Event",
        "Get one event in full, with its notes, links, attendees and linked note.",
        effect: .reads,
        parameters: [eventIdentifier]
    )

    static let createEventDefinition = AgentToolDefinition(
        "Create Event",
        "Create a calendar event. A start without a time makes an all-day event.",
        effect: .adds,
        parameters: [
            .required("title", "Event title."),
            .required("start", "yyyy-MM-ddTHH:mm in the user's time zone, or yyyy-MM-dd for an all-day event."),
            .optional("end", "Same form as start. For all-day events, the last day. Default one hour, or one day."),
            .optional("calendar_id", "Calendar to add it to. Default the user's default calendar."),
            .optional("location", "Place name or address."),
            .optional("notes", "Event notes.")
        ]
    )

    static let updateEventDefinition = AgentToolDefinition(
        "Update Event",
        """
        Change the given fields of an event. For recurring events, only this occurrence changes. \
        The event's ID can change, so use the one returned. The replaced details can't be recovered.
        """,
        effect: .overwrites,
        parameters: [
            eventIdentifier,
            .optional("title", "New title."),
            .optional("start", "New start. The length is kept unless end is given. For all-day events, a day."),
            .optional("end", "New end. For all-day events, the last day."),
            .optional("calendar_id", "Calendar to move it to."),
            .optional("location", "New location. Empty removes it."),
            .optional("notes", "New notes, replacing the old ones. Empty removes them.")
        ]
    )

    static let deleteEventDefinition = AgentToolDefinition(
        "Delete Event",
        """
        Permanently delete an event, which can't be recovered. For recurring events, only this occurrence is deleted. \
        Attendees may be told it was cancelled. Confirm with the user first.
        """,
        effect: .deletes,
        parameters: [eventIdentifier]
    )
}
