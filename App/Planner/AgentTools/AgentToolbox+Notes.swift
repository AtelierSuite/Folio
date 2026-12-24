import Foundation

extension AgentToolbox {
    private var noteActions: NoteIntentActions {
        NoteIntentActions(library: notesLibrary)
    }

    func listNotes(_ arguments: AgentToolArguments) async throws -> AgentListResult<AgentNoteResult> {
        let store = try await noteStore()
        let query = arguments.string("query")
        let limit = arguments.integer("limit")
        let files = try await store.containedNotes(among: notesLibrary.notes)
        guard let query else {
            return AgentListResult(files, limit: limit) {
                AgentNoteResult(NoteEntity(placeholderFor: $0), calendar: calendar)
            }
        }
        let found = try await store.entities(for: files) {
            Self.matches(query, in: [$0.title, $0.plainText] + $0.tags)
        }
        return AgentListResult(found, limit: limit) { AgentNoteResult($0, calendar: calendar) }
    }

    func getNote(_ arguments: AgentToolArguments) async throws -> AgentNoteResult {
        try await result(at: try await noteURL(arguments))
    }

    func createNote(_ arguments: AgentToolArguments) async throws -> AgentNoteResult {
        let title = try arguments.requiredString("title")
        _ = try await noteStore()
        return try result(for: try await NoteIntentActions.rewording {
            try await notesLibrary.createNote(titled: title, text: arguments.string("text") ?? "")
        })
    }

    func updateNote(_ arguments: AgentToolArguments) async throws -> AgentNoteResult {
        let url = try await noteURL(arguments)
        let title = arguments.string("title")
        if let title, NoteFileNaming.sanitizedTitle(title).isEmpty { throw PlannerIntentError.emptyTitle }
        guard let text = arguments.string("text") else {
            return try result(for: try await edit(url, renamingTo: title, nil))
        }
        return try result(for: try await edit(url, renamingTo: title) {
            NoteTextAppending.replacingBody(of: $0, with: text)
        })
    }

    func appendToNote(_ arguments: AgentToolArguments) async throws -> AgentNoteResult {
        try await append(try arguments.requiredString("text"), to: try await noteURL(arguments))
    }

    func deleteNote(_ arguments: AgentToolArguments) async throws -> AgentDeletionResult {
        let url = try await noteURL(arguments)
        try await NoteIntentActions.rewording {
            try await notesLibrary.moveToTrashFromOutside(url, isShowingDialog: isShowingDialog)
        }
        return AgentDeletionResult(deleted: url.noteTitle)
    }

    func getDailyNote(_ arguments: AgentToolArguments) async throws -> AgentOptionalNoteResult {
        let day = try day(arguments)
        _ = try await noteStore()
        return try await optionalResult(at: notesLibrary.dailyNote(on: day, timeZone: calendar.timeZone)?.url)
    }

    func appendToDailyNote(_ arguments: AgentToolArguments) async throws -> AgentNoteResult {
        let text = try arguments.requiredString("text")
        let day = try day(arguments)
        let store = try await noteStore()
        let timeZone = calendar.timeZone
        guard notesLibrary.dailyNote(on: day, timeZone: timeZone) != nil
            || store.canCreateNote(atRelativePath: DailyNoteNaming.relativePath(for: day, timeZone: timeZone)) else {
            throw PlannerIntentError.notesUnavailable
        }
        let url = try await NoteIntentActions.rewording {
            try await notesLibrary.createDailyNote(on: day, timeZone: timeZone)
        }
        return try await append(text, to: try await contained(url))
    }

    func getEventNote(_ arguments: AgentToolArguments) async throws -> AgentOptionalNoteResult {
        let event = try await event(arguments)
        _ = try await noteStore()
        return try await optionalResult(at: notesLibrary.linkedNote(for: event)?.url)
    }

    func appendToEventNote(_ arguments: AgentToolArguments) async throws -> AgentNoteResult {
        let text = try arguments.requiredString("text")
        let event = try await event(arguments)
        _ = try await noteStore()
        if let linked = notesLibrary.linkedNote(for: event)?.url {
            return try await append(text, to: try await contained(linked))
        }
        try Task.checkCancellation()
        let created = try await noteActions.eventNote(
            for: event, calendarStore: calendarStore, timeZone: calendar.timeZone
        )
        return try await append(text, to: try await contained(created.url))
    }

    private func append(_ text: String, to url: URL) async throws -> AgentNoteResult {
        try result(for: try await edit(url) { NoteTextAppending.appending(text, to: $0) })
    }

    private func edit(
        _ url: URL, renamingTo title: String? = nil, _ transform: (@Sendable (String) -> String)?
    ) async throws -> Note {
        try await NoteIntentActions.rewording {
            try await notesLibrary.editFromOutside(
                url, renamingTo: title, isShowingDialog: isShowingDialog, transform
            )
        }
    }

    private func noteStore() async throws -> NoteFileStore {
        await notesLibrary.start()
        guard let store = notesLibrary.store else { throw PlannerIntentError.notesUnavailable }
        return store
    }

    private func day(_ arguments: AgentToolArguments) throws -> Date {
        try arguments.date("date", calendar: calendar)?.date ?? now()
    }

    private func noteURL(_ arguments: AgentToolArguments) async throws -> URL {
        let identifier = try arguments.requiredString("note_id")
        let store = try await noteStore()
        let folders = identifier.split(separator: "/", omittingEmptySubsequences: false)
        guard !folders.contains(where: { $0.isEmpty || $0.hasPrefix(".") }) else {
            throw PlannerIntentError.noteNotFound
        }
        return try await contained(store.rootURL.appending(path: identifier))
    }

    private func contained(_ url: URL) async throws -> URL {
        guard let url = await notesLibrary.store?.containedNote(at: url) else { throw PlannerIntentError.noteNotFound }
        return url
    }

    private func result(at url: URL) async throws -> AgentNoteResult {
        try result(for: try await NoteIntentActions.rewording { try await notesLibrary.read(url) })
    }

    private func result(for note: Note) throws -> AgentNoteResult {
        AgentNoteResult(
            try noteActions.entity(for: note), text: MarkdownNoteFile(contents: note.text).body, calendar: calendar
        )
    }

    private func optionalResult(at url: URL?) async throws -> AgentOptionalNoteResult {
        guard let url else { return AgentOptionalNoteResult(note: nil) }
        return AgentOptionalNoteResult(note: try await result(at: try await contained(url)))
    }
}
