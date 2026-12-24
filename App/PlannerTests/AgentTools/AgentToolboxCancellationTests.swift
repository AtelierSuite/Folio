import Foundation
import Testing
@testable import Planner

@MainActor
struct AgentToolboxCancellationTests {
    @Test(arguments: [
        (AgentToolName.appendToNote, ["text": "Late"]), (.updateNote, ["title": "Renamed"]), (.deleteNote, [:])
    ])
    func aCallCancelledWhileItWaitsToWriteLeavesTheNoteAlone(
        tool: AgentToolName, arguments: [String: String]
    ) async throws {
        let fixture = try await AgentToolboxFixture()
        let note = try await fixture.library.createNote(titled: "Log", text: "Kept")
        let held = HeldFileCoordination(writingAt: note.url)

        let call = Task {
            try await fixture.call(tool, arguments.merging(["note_id": "Log.md"]) { _, new in new }).count
        }
        try await Task.sleep(for: .milliseconds(300))
        call.cancel()
        held.release()

        await #expect(throws: (any Error).self) { try await call.value }
        #expect(try String(contentsOf: note.url, encoding: .utf8) == "Kept")
        #expect(fixture.library.outsideEdits.isEmpty)
    }

    @Test func aWriteCancelledAfterReadingLeavesTheNoteAlone() async throws {
        let directory = try TemporaryDirectory()
        let store = NoteFileStore(rootURL: directory.url)
        let note = try await store.createNote(titled: "Log", text: "Kept")
        let held = HeldFileCoordination(readingAt: note.url)

        let edit = Task {
            try await FileCoordination.$cancelsWritesWithTask.withValue(true) {
                try await store.edit(note.url) { _ in "Late" }
            }
        }
        try await Task.sleep(for: .milliseconds(300))
        edit.cancel()
        held.release()

        await #expect(throws: (any Error).self) { try await edit.value }
        #expect(try String(contentsOf: note.url, encoding: .utf8) == "Kept")
    }

    @Test func aChangeCancelledWhileTheEventIsLookedUpIsNotSaved() async throws {
        let fixture = try await AgentToolboxFixture()
        fixture.seed([IntentTestSupport.event("Lunch", start: Fixtures.date(2026, 10, 29, hour: 12))])
        let listed = try await fixture.call(.listEvents)
        let identifier = try #require((listed["items"] as? [[String: Any]])?.first?["id"] as? String)
        fixture.source.setFetchDelay(.milliseconds(300))

        for (tool, arguments) in [(AgentToolName.updateEvent, ["title": "Late"]), (.deleteEvent, [:])] {
            let call = Task {
                try await fixture.call(tool, arguments.merging(["event_id": identifier]) { _, new in new }).count
            }
            try await Task.sleep(for: .milliseconds(100))
            call.cancel()
            await #expect(throws: CancellationError.self) { try await call.value }
        }
        #expect(fixture.source.eventWriteCalls.isEmpty)
    }

    @Test func aDeletionCancelledWhileThePersonTypesBringsTheNoteBack() async throws {
        let fixture = try await AgentToolboxFixture()
        let note = try await fixture.library.createNote(titled: "Trip", text: "Kyoto")
        let edited = NoteEditingSession(url: note.url, library: fixture.library, typingPause: .zero)
        let other = NoteEditingSession(url: note.url, library: fixture.library, typingPause: .zero)
        await edited.load()
        await other.load()
        var deletion: Task<Int, any Error>?
        edited.hasPendingInput = {
            guard !FileManager.default.fileExists(atPath: note.url.path(percentEncoded: false)) else { return false }
            // Another note takes the name meanwhile, so the note comes back under a different one.
            try? Data("Other".utf8).write(to: note.url)
            deletion?.cancel()
            return true
        }

        deletion = Task { try await fixture.call(.deleteNote, ["note_id": "Trip.md"]).count }

        await #expect(throws: AgentToolError.noteEditedMeanwhile) { try await deletion?.value }
        for session in [edited, other] {
            #expect(session.title == "Trip 2")
            #expect(!session.isClosed)
        }
        #expect(try String(contentsOf: edited.url, encoding: .utf8) == "Kyoto")
        #expect(fixture.library.trashedNotes.isEmpty)
    }
}
