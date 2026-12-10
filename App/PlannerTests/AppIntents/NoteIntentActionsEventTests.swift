import Foundation
import Testing
@testable import Planner

@MainActor
struct NoteIntentActionsEventTests {
    private let directory: TemporaryDirectory
    private let library: NotesLibrary
    private let store: CalendarStore
    private let actions: NoteIntentActions
    private let event = Fixtures.event(local: "standup", start: Fixtures.date(2026, 10, 29, hour: 9))

    init() async throws {
        directory = try TemporaryDirectory()
        let defaults = try #require(UserDefaults(suiteName: "NoteIntentActionsEventTests.\(UUID().uuidString)"))
        let settings = NotesStorageSettings(defaults: defaults)
        settings.mode = .onMyDevice
        library = NotesLibrary(settings: settings)
        await library.start()
        try await library.switchMode(
            to: .customFolder, folderURL: try directory.makeSubdirectory("Vault"), migratingNotes: false
        )
        let source = FakeCalendarDataSource(events: [event], calendars: [Fixtures.plannerCalendar("calendar-1")])
        store = CalendarStore(source: source, visibilityStorage: try IntentTestSupport.visibilityStorage())
        actions = NoteIntentActions(library: library)
    }

    @Test func eventNoteIsCreatedOnceAndLinked() async throws {
        let first = try await actions.eventNote(for: event, calendarStore: store)
        let second = try await actions.eventNote(for: event, calendarStore: store)

        #expect(first.id == second.id)
        #expect(library.linkedNote(for: event)?.url.lastPathComponent == first.url.lastPathComponent)
    }

    @Test func gettingAnEventNoteNeverCreatesIt() async throws {
        #expect(try await actions.existingEventNote(for: event) == nil)
        #expect(library.linkedNote(for: event) == nil)

        let created = try await actions.eventNote(for: event, calendarStore: store)
        #expect(try await actions.existingEventNote(for: event)?.id == created.id)
    }

    @Test func appendingToAnEventNoteCreatesItFirst() async throws {
        let note = try await actions.appendToEventNote("- Ask about budget", for: event, calendarStore: store)

        #expect(library.linkedNote(for: event) != nil)
        #expect(try await library.read(note.url).text.contains("\n- Ask about budget"))
    }

    @Test func linkingAnExistingNoteMakesItTheEventsNote() async throws {
        let note = try await actions.createNote(titled: "Agenda ideas", text: "- Budget")

        try await actions.link(note, to: event, calendarStore: store)
        try await actions.link(note, to: event, calendarStore: store)

        #expect(library.eventLinks(forNote: note.url).count == 1)
        #expect(try await actions.eventNote(for: event, calendarStore: store).id == note.id)
    }
}
