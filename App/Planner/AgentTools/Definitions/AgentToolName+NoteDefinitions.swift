import Foundation

extension AgentToolName {
    private static let noteIdentifier = AgentToolParameter.required("note_id", "Note ID from list_notes.")
    private static let eventIdentifier = AgentToolParameter.required("event_id", "Event ID from list_events.")
    private static let addedText = AgentToolParameter.required("text", "Markdown to add on a new line at the end.")
    private static let day = AgentToolParameter.optional("date", "The day, yyyy-MM-dd. Default today.")

    static let listNotesDefinition = AgentToolDefinition(
        "List Notes",
        "List the user's notes. Use get_note for the text.",
        effect: .reads,
        parameters: [
            .optional("query", "Only notes whose title, text or tags contain all of these words."),
            .limit
        ]
    )

    static let getNoteDefinition = AgentToolDefinition(
        "Get Note", "Get a note with its Markdown text.", effect: .reads, parameters: [noteIdentifier]
    )

    static let createNoteDefinition = AgentToolDefinition(
        "Create Note",
        "Create a standalone Markdown note. For a day or an event, append to its note instead.",
        effect: .adds,
        parameters: [
            .required("title", "Note title."),
            .optional("text", "Markdown text.")
        ]
    )

    static let updateNoteDefinition = AgentToolDefinition(
        "Update Note",
        """
        Rename a note or replace its whole text. To add to it, use append_to_note. \
        Replaced text can't be recovered, so read the note first. \
        Renaming changes the note's ID, so use the one returned.
        """,
        effect: .overwrites,
        parameters: [
            noteIdentifier,
            .optional("title", "New title."),
            .optional("text", "Markdown that replaces all of the note's text.")
        ]
    )

    static let appendToNoteDefinition = AgentToolDefinition(
        "Append to Note", "Add text to the end of a note.", effect: .adds, parameters: [noteIdentifier, addedText]
    )

    static let deleteNoteDefinition = AgentToolDefinition(
        "Delete Note",
        "Move a note to Recently Deleted, where the user can restore it.",
        effect: .deletes,
        parameters: [noteIdentifier]
    )

    static let getDailyNoteDefinition = AgentToolDefinition(
        "Get Daily Note",
        "Get the note for a day. The note is missing from the result when that day has none.",
        effect: .reads,
        parameters: [day]
    )

    static let appendToDailyNoteDefinition = AgentToolDefinition(
        "Append to Daily Note",
        "Add text to the end of a day's note, creating the note if needed.",
        effect: .adds,
        parameters: [addedText, day]
    )

    static let getEventNoteDefinition = AgentToolDefinition(
        "Get Event Note",
        "Get the note linked to an event. The note is missing from the result when the event has none.",
        effect: .reads,
        parameters: [eventIdentifier]
    )

    static let appendToEventNoteDefinition = AgentToolDefinition(
        "Append to Event Note",
        "Add text to the end of an event's linked note, creating the note if needed.",
        effect: .adds,
        parameters: [eventIdentifier, addedText]
    )
}
