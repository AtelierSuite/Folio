import Foundation

extension AgentToolName {
    public var definition: AgentToolDefinition {
        switch self {
        case .listCalendars: Self.listCalendarsDefinition
        case .listEvents: Self.listEventsDefinition
        case .getEvent: Self.getEventDefinition
        case .createEvent: Self.createEventDefinition
        case .updateEvent: Self.updateEventDefinition
        case .deleteEvent: Self.deleteEventDefinition
        case .listReminders: Self.listRemindersDefinition
        case .createReminder: Self.createReminderDefinition
        case .updateReminder: Self.updateReminderDefinition
        case .completeReminder: Self.completeReminderDefinition
        case .deleteReminder: Self.deleteReminderDefinition
        case .listNotes: Self.listNotesDefinition
        case .getNote: Self.getNoteDefinition
        case .createNote: Self.createNoteDefinition
        case .updateNote: Self.updateNoteDefinition
        case .appendToNote: Self.appendToNoteDefinition
        case .deleteNote: Self.deleteNoteDefinition
        case .getDailyNote: Self.getDailyNoteDefinition
        case .appendToDailyNote: Self.appendToDailyNoteDefinition
        case .getEventNote: Self.getEventNoteDefinition
        case .appendToEventNote: Self.appendToEventNoteDefinition
        }
    }

    private static let listCalendarsDefinition = AgentToolDefinition(
        "List Calendars",
        "List the user's calendars and reminder lists, with the IDs other tools take, and the current time.",
        effect: .reads
    )
}
