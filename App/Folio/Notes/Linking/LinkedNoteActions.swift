import Planner
import SwiftUI

/// Opens the note linked to an event or a day, creating it first when there isn't one.
/// Shared by the event detail view, the day view and context menus.
@MainActor
struct LinkedNoteActions {
    let library: NotesLibrary
    let calendarStore: CalendarStore
    let router: AppRouter

    func openNote(for event: CalendarEvent) async throws {
        router.open(.note(try await Self.noteURL(for: event, library: library, calendarStore: calendarStore)))
    }

    /// The event's note, created and linked first when there isn't one.
    static func noteURL(
        for event: CalendarEvent, library: NotesLibrary, calendarStore: CalendarStore
    ) async throws -> URL {
        let isNew = library.linkedNote(for: event) == nil
        let url = try await library.createNote(for: event)
        if isNew, LinkedNoteSettings.writesLinkToEvent(), let link = library.deepLink(for: url) {
            _ = try? await calendarStore.addNoteLink(link, to: event)
        }
        return url
    }

    func openDailyNote(on date: Date) async throws {
        let url = try await library.createDailyNote(on: date)
        router.open(.note(url))
    }
}
