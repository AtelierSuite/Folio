import Foundation

extension NoteIntentActions {
    /// The note linked to `event`, created from the event note template when there isn't one;
    /// the link goes into the event too when the person turned that on.
    public func eventNote(
        for event: CalendarEvent, calendarStore: CalendarStore, timeZone: TimeZone = .current
    ) async throws -> NoteEntity {
        try await requireStore()
        let isNew = library.linkedNote(for: event) == nil
        let url = try await Self.rewording { try await library.createNote(for: event, timeZone: timeZone) }
        if isNew {
            await writeLink(to: url, into: event, calendarStore: calendarStore)
        }
        return try entity(for: try await Self.rewording { try await library.read(url) })
    }

    /// The note linked to `event`, or nil when there isn't one; never creates it or touches the event.
    public func existingEventNote(for event: CalendarEvent) async throws -> NoteEntity? {
        try await requireStore()
        guard let linked = library.linkedNote(for: event) else { return nil }
        return try entity(for: try await Self.rewording { try await library.read(linked.url) })
    }

    public func appendToEventNote(
        _ text: String, for event: CalendarEvent, calendarStore: CalendarStore
    ) async throws -> NoteEntity {
        try await append(text, to: try await eventNote(for: event, calendarStore: calendarStore))
    }

    public func link(_ note: NoteEntity, to event: CalendarEvent, calendarStore: CalendarStore) async throws {
        let url = try await url(for: note)
        guard library.eventLink(forNote: url, to: event) == nil else { return }
        library.link(url, to: event)
        guard library.eventLink(forNote: url, to: event) != nil else { throw PlannerIntentError.notesUnavailable }
        await writeLink(to: url, into: event, calendarStore: calendarStore)
    }

    private func requireStore() async throws {
        await library.start()
        guard library.store != nil else { throw PlannerIntentError.notesUnavailable }
    }

    private func writeLink(to url: URL, into event: CalendarEvent, calendarStore: CalendarStore) async {
        guard LinkedNoteSettings.writesLinkToEvent(), let deepLink = library.deepLink(for: url) else { return }
        _ = try? await calendarStore.addNoteLink(deepLink, to: event)
    }
}
