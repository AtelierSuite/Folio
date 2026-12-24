import Foundation
import Testing
@testable import Planner

@MainActor
struct AgentToolboxTests {
    @Test func refusesEveryChangeUnlessAllowed() async throws {
        let fixture = try await AgentToolboxFixture()

        for tool in AgentToolName.allCases where tool.definition.effect != .reads {
            await #expect(throws: AgentToolError.changesNotAllowed) {
                _ = try await fixture.call(tool, allowsChanges: false)
            }
        }
        #expect(fixture.source.eventWriteCalls.isEmpty)
    }

    @Test func rejectsArgumentsTheToolDoesNotDeclare() async throws {
        let fixture = try await AgentToolboxFixture()

        await #expect(throws: AgentToolError.invalidArguments("Unknown argument: startDate")) {
            _ = try await fixture.call(.listEvents, ["startDate": "2026-10-29"])
        }
        await #expect(throws: AgentToolError.invalidArguments("Missing argument: title")) {
            _ = try await fixture.call(.createReminder)
        }
        await #expect(throws: AgentToolError.invalidArguments("limit must be of type integer.")) {
            _ = try await fixture.call(.listNotes, ["limit": "5"])
        }
        await #expect(throws: AgentToolError.unknownTool("format_disk")) {
            _ = try await fixture.toolbox.call("format_disk", arguments: Data("{}".utf8), allowsChanges: true)
        }
    }

    @Test func listsCalendarsWithTheirDefaults() async throws {
        let fixture = try await AgentToolboxFixture(hiding: ["home"])

        let calendars = try #require(try await fixture.call(.listCalendars)["calendars"] as? [[String: Any]])

        let work = try #require(calendars.first { $0["id"] as? String == "work" })
        let home = try #require(calendars.first { $0["id"] as? String == "home" })
        #expect(work["is_default"] as? Bool == true)
        #expect(home["is_hidden"] as? Bool == true)
    }

    @Test func reportsMissingAccess() async throws {
        let fixture = try await AgentToolboxFixture()
        fixture.source.setAuthorization(.denied, for: .event)
        let toolbox = AgentToolbox(
            calendarStore: CalendarStore(
                source: fixture.source, visibilityStorage: try IntentTestSupport.visibilityStorage()
            ),
            notesLibrary: fixture.library
        )

        await #expect(throws: PlannerIntentError.noCalendarAccess) {
            _ = try await toolbox.call("list_events", arguments: Data("{}".utf8), allowsChanges: true)
        }
    }

    @Test(arguments: ["2026-13-01", "tomorrow", "2026-10-29T25:00", "2026-10-29junk", "", "99999-01-01", "nan", "inf"])
    func rejectsDatesItCannotRead(text: String) {
        #expect(throws: AgentToolError.self) { try AgentDate(text, calendar: Fixtures.calendar) }
    }

    @Test(arguments: ["a#work#99999999999999", "a#work#9223372036854775807", "a#work#1e400", "a#work#nan"])
    func rejectsEventIdentifiersItCannotRead(identifier: String) {
        #expect(throws: AgentToolError.self) { try AgentEventIdentifier(identifier) }
    }

    @Test(arguments: ["1e400", "1.5", "99999999999999999999"])
    func rejectsNumbersItCannotUse(number: String) async throws {
        let fixture = try await AgentToolboxFixture()

        await #expect(throws: AgentToolError.self) {
            _ = try await fixture.toolbox.call(
                "list_notes", arguments: Data("{\"limit\": \(number)}".utf8), allowsChanges: true
            )
        }
        _ = try await fixture.call(.listNotes, ["limit": Int.max])
        _ = try await fixture.call(.listNotes, ["limit": Int.min])
    }

    @Test func aCancelledCallChangesNoCalendar() async throws {
        let fixture = try await AgentToolboxFixture()

        let creation = Task { @MainActor in
            try await fixture.call(.createEvent, ["title": "Lunch", "start": "2026-10-29T12:00"]).count
        }
        creation.cancel()

        await #expect(throws: CancellationError.self) { try await creation.value }
        #expect(fixture.source.eventWriteCalls.isEmpty)
    }

    @Test func toolsThatLoseDataAreMarkedAndSaySo() {
        let destructive = Set(AgentToolName.allCases.filter(\.definition.isDestructive))

        #expect(destructive == [
            .updateEvent, .deleteEvent, .updateReminder, .deleteReminder, .updateNote, .deleteNote
        ])
        for tool in destructive.subtracting([.deleteNote]) {
            #expect(tool.definition.description.contains("can't be recovered"))
        }
    }
}
