import Foundation
import Synchronization
import Testing
@testable import Planner

@MainActor
struct AgentToolboxFixture {
    let source: FakeCalendarDataSource
    let library: NotesLibrary
    let toolbox: AgentToolbox
    private let directory: TemporaryDirectory

    init(hiding hidden: Set<String> = []) async throws {
        source = FakeCalendarDataSource(calendars: [
            Fixtures.plannerCalendar("work"),
            Fixtures.plannerCalendar("home"),
            Fixtures.plannerCalendar("list-1", kind: .reminder),
            Fixtures.plannerCalendar("list-2", kind: .reminder)
        ])
        source.setDefaultEventCalendarIdentifier("work")
        directory = try TemporaryDirectory()
        let defaults = try #require(UserDefaults(suiteName: "AgentToolboxTests.\(UUID().uuidString)"))
        let settings = NotesStorageSettings(defaults: defaults)
        settings.mode = .onMyDevice
        library = NotesLibrary(settings: settings)
        await library.start()
        try await library.switchMode(
            to: .customFolder, folderURL: try directory.makeSubdirectory("Vault"), migratingNotes: false
        )
        let visibilityStorage = try IntentTestSupport.visibilityStorage(hiding: hidden)
        toolbox = AgentToolbox(
            calendarStore: CalendarStore(source: source, visibilityStorage: visibilityStorage),
            notesLibrary: library,
            visibilityStorage: visibilityStorage,
            calendar: Fixtures.calendar,
            now: { IntentTestSupport.now }
        )
    }

    func call(
        _ tool: AgentToolName, _ arguments: [String: Any] = [:], allowsChanges: Bool = true
    ) async throws -> [String: Any] {
        let data = try JSONSerialization.data(withJSONObject: arguments)
        let result = try await toolbox.call(tool.rawValue, arguments: data, allowsChanges: allowsChanges)
        return try #require(try JSONSerialization.jsonObject(with: result) as? [String: Any])
    }

    func titles(_ tool: AgentToolName, _ arguments: [String: Any] = [:]) async throws -> [String] {
        let items = try #require(try await call(tool, arguments)["items"] as? [[String: Any]])
        return items.compactMap { $0["title"] as? String }
    }

    func seed(_ events: [CalendarEvent]) {
        source.replaceEvents(events)
        source.state.withLock { state in
            for event in events {
                state.eventWriting.drafts[event.reference.localIdentifier] = EventDraft(
                    title: event.title,
                    calendarIdentifier: event.calendarIdentifier,
                    startDate: event.startDate,
                    endDate: event.endDate,
                    isAllDay: event.isAllDay
                )
            }
        }
    }
}
