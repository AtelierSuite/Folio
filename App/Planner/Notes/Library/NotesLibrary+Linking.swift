import Foundation

extension NotesLibrary {
    public func linkedNote(for event: CalendarEvent) -> LinkedNote? {
        linkedNotes.note(linkedTo: event.reference)
    }

    public func dailyNote(on date: Date, timeZone: TimeZone = .current) -> LinkedNote? {
        linkedNotes.dailyNote(on: date, timeZone: timeZone)
    }

    public func eventLinks(forNote url: URL) -> [NoteLink] {
        store?.relativePath(of: url).flatMap { noteLinks[$0] } ?? []
    }

    public func deepLink(for url: URL) -> URL? {
        store?.relativePath(of: url).flatMap(NoteDeepLink.url(forRelativePath:))
    }

    public func noteURL(forDeepLink deepLink: URL) -> URL? {
        NoteDeepLink.relativePath(from: deepLink).flatMap(noteURL(forEntityIdentifier:))
    }

    /// Returns the note already linked to `event` if there is one.
    public func createNote(for event: CalendarEvent, timeZone: TimeZone = .current) async throws -> URL {
        if let existing = linkedNote(for: event) {
            return existing.url
        }
        let template = LinkedNoteTemplate.eventNote(for: event, timeZone: timeZone)
        let note = try await createNote(titled: template.title, text: template.text)
        link(note.url, to: event, timeZone: timeZone)
        return note.url
    }

    /// Returns the day's note already in the library if there is one.
    public func createDailyNote(on date: Date, timeZone: TimeZone = .current) async throws -> URL {
        if let existing = dailyNote(on: date, timeZone: timeZone) {
            return existing.url
        }
        let template = LinkedNoteTemplate.dailyNote(on: date, timeZone: timeZone)
        let note = try await requireStore().createNoteIfMissing(
            atRelativePath: DailyNoteNaming.relativePath(for: date, timeZone: timeZone), text: template.text
        )
        await refresh()
        return note.url
    }

    public func link(_ url: URL, to event: CalendarEvent, timeZone: TimeZone = .current) {
        guard let location = indexLocation, let path = store?.relativePath(of: url) else { return }
        index.link(notePath: path, in: location, to: NoteLinkEvent(event: event, timeZone: timeZone))
        updateLinkedNotes()
    }

    public func unlink(_ url: URL) {
        guard let location = indexLocation, let path = store?.relativePath(of: url) else { return }
        removeLinks(index.unlink(notePath: path, in: location))
    }

    public func unlink(_ url: URL, fromEventKey eventKey: String) {
        guard let location = indexLocation, let path = store?.relativePath(of: url) else { return }
        removeLinks(index.unlink(notePath: path, from: eventKey, in: location))
    }

    public func eventLink(forNote url: URL, to event: CalendarEvent) -> NoteLink? {
        eventLinks(forNote: url).first { $0.event.matches(event) }
    }

    /// The event is gone, so there is no URL to clean up on it.
    func unlinkEvent(_ eventKey: String) {
        guard let location = indexLocation else { return }
        index.unlink(eventKey: eventKey, in: location)
        updateLinkedNotes()
    }

    func moveLinks(from oldURL: URL, to newURL: URL) {
        guard let location = indexLocation, let store,
              let oldPath = store.relativePath(of: oldURL), let newPath = store.relativePath(of: newURL) else {
            return
        }
        index.moveLinks(from: oldPath, to: newPath, in: location)
        updateLinkedNotes()
    }

    func removeLinks(_ links: [NoteLink]) {
        updateLinkedNotes()
        if !links.isEmpty {
            onLinksRemoved?(links)
        }
    }

    func handleNotesDidChange(from previousNotes: [NoteFile]) {
        guard indexLocation != nil else {
            if !noteLinks.isEmpty { noteLinks = [:] }
            if linkedNotes != LinkedNoteIndex() { linkedNotes = LinkedNoteIndex() }
            return
        }
        let previousPaths = Set(previousNotes.map(\.relativePath))
        let currentPaths = Set(notes.map(\.relativePath))
        if previousPaths != currentPaths {
            updateLinkedNotes()
            return
        }
        let rebuilt = buildLinkedNoteIndex(from: noteLinks)
        if rebuilt != linkedNotes {
            linkedNotes = rebuilt
        }
    }

    /// Links come from the index and are matched to the listed notes; nothing is read from the notes themselves.
    func updateLinkedNotes() {
        guard let location = indexLocation else {
            noteLinks = [:]
            linkedNotes = LinkedNoteIndex()
            return
        }
        let links = Dictionary(grouping: index.links(in: location), by: \.notePath)
        noteLinks = links
        linkedNotes = buildLinkedNoteIndex(from: links)
    }

    private func buildLinkedNoteIndex(from links: [String: [NoteLink]]) -> LinkedNoteIndex {
        let files = Dictionary(notes.map { ($0.relativePath, $0) }, uniquingKeysWith: { first, _ in first })
        let linked = links.values.joined().compactMap { link in
            files[link.notePath].map { LinkedNote(file: $0, eventKey: link.event.eventKey, dayKey: link.event.dayKey) }
        }
        let daily = notes.filter { DailyNoteNaming.dayKey(ofRelativePath: $0.relativePath) != nil }
            .map { LinkedNote(file: $0) }
        return LinkedNoteIndex(notes: daily + linked)
    }
}

extension NotesLibrary {
    /// The start of a note's text, read from its file when shown; downloading it first if needed.
    public func preview(of url: URL) async -> String {
        guard let note = try? await read(url) else { return "" }
        return await Self.plainTextPreview(of: note.text)
    }

    @concurrent
    private nonisolated static func plainTextPreview(of text: String) async -> String {
        String(MarkdownDocument(parsing: text).plainText.prefix(LinkedNote.previewLength))
    }
}
