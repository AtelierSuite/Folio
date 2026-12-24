import Foundation

extension AgentToolbox {
    private var noteActions: NoteIntentActions {
        NoteIntentActions(library: notesLibrary)
    }

    func listNotes(_ arguments: AgentToolArguments) async throws -> AgentListResult<AgentNoteResult> {
        await notesLibrary.start()
        guard let store = notesLibrary.store else { throw PlannerIntentError.notesUnavailable }
        let query = arguments.string("query")
        var found: [AgentNoteResult] = []
        for file in notesLibrary.notes {
            let entity = query == nil ? NoteEntity(placeholderFor: file) : await store.entity(for: file)
            if Self.matches(query, in: [entity.title, entity.plainText] + entity.tags) {
                found.append(AgentNoteResult(entity, calendar: calendar))
            }
        }
        return AgentListResult(found, limit: arguments.integer("limit")) { $0 }
    }

    func getNote(_ arguments: AgentToolArguments) async throws -> AgentNoteResult {
        try await result(for: try await note(arguments))
    }

    func createNote(_ arguments: AgentToolArguments) async throws -> AgentNoteResult {
        let title = try arguments.requiredString("title")
        return try await result(for: noteActions.createNote(titled: title, text: arguments.string("text") ?? ""))
    }

    func updateNote(_ arguments: AgentToolArguments) async throws -> AgentNoteResult {
        let edited = try await noteActions.edit(
            try await note(arguments), newTitle: arguments.string("title"), newText: arguments.string("text")
        )
        return try await result(for: edited)
    }

    func appendToNote(_ arguments: AgentToolArguments) async throws -> AgentNoteResult {
        let text = try arguments.requiredString("text")
        return try await result(for: noteActions.append(text, to: try await note(arguments)))
    }

    func deleteNote(_ arguments: AgentToolArguments) async throws -> AgentDeletionResult {
        let note = try await note(arguments)
        try await noteActions.moveToTrash(note)
        return AgentDeletionResult(deleted: note.title)
    }

    func getDailyNote(_ arguments: AgentToolArguments) async throws -> AgentOptionalNoteResult {
        try await optionalResult(for: noteActions.existingDailyNote(on: try day(arguments)))
    }

    func appendToDailyNote(_ arguments: AgentToolArguments) async throws -> AgentNoteResult {
        let text = try arguments.requiredString("text")
        return try await result(for: noteActions.appendToDailyNote(text, on: try day(arguments)))
    }

    func getEventNote(_ arguments: AgentToolArguments) async throws -> AgentOptionalNoteResult {
        try await optionalResult(for: noteActions.existingEventNote(for: try await event(arguments)))
    }

    func appendToEventNote(_ arguments: AgentToolArguments) async throws -> AgentNoteResult {
        let text = try arguments.requiredString("text")
        let event = try await event(arguments)
        return try await result(
            for: noteActions.appendToEventNote(text, for: event, calendarStore: calendarStore)
        )
    }

    private func day(_ arguments: AgentToolArguments) throws -> Date {
        try arguments.date("date", calendar: calendar)?.date ?? now()
    }

    private func note(_ arguments: AgentToolArguments) async throws -> NoteEntity {
        let identifier = try arguments.requiredString("note_id")
        await notesLibrary.start()
        guard notesLibrary.store != nil else { throw PlannerIntentError.notesUnavailable }
        guard let note = await notesLibrary.noteEntities(for: [identifier]).first else {
            throw PlannerIntentError.noteNotFound
        }
        return note
    }

    private func result(for entity: NoteEntity) async throws -> AgentNoteResult {
        let note = try await NoteIntentActions.rewording { try await notesLibrary.read(entity.url) }
        return AgentNoteResult(entity, text: MarkdownNoteFile(contents: note.text).body, calendar: calendar)
    }

    private func optionalResult(for entity: NoteEntity?) async throws -> AgentOptionalNoteResult {
        guard let entity else { return AgentOptionalNoteResult(note: nil) }
        return AgentOptionalNoteResult(note: try await result(for: entity))
    }
}
