import Foundation
import Testing
@testable import Planner

@MainActor
struct AgentToolboxOpenNoteTests {
    private func openNote(
        in fixture: AgentToolboxFixture, typingPause: Duration = .zero, saveDelay: Duration = .seconds(60)
    ) async throws -> NoteEditingSession {
        let note = try await fixture.library.createNote(titled: "Trip", text: "Kyoto\n")
        let session = NoteEditingSession(
            url: note.url, library: fixture.library, saveDelay: saveDelay, typingPause: typingPause
        )
        await session.load()
        return session
    }

    private func append(_ text: String, in fixture: AgentToolboxFixture) async throws {
        _ = try await fixture.call(.appendToNote, ["note_id": "Trip.md", "text": text])
    }

    @Test func showsEditsInAnOpenNoteStraightAway() async throws {
        let fixture = try await AgentToolboxFixture()
        let session = try await openNote(in: fixture)

        try await append("Nara", in: fixture)
        try await append("Osaka", in: fixture)

        #expect(session.text == "Kyoto\nNara\nOsaka\n")
        #expect(!session.hasUnsavedChanges)
        session.text += "Typed\n"
        #expect(await session.flush())
        #expect(session.conflictedCopyURL == nil)
        #expect(try String(contentsOf: session.url, encoding: .utf8) == "Kyoto\nNara\nOsaka\nTyped\n")
    }

    @Test func refusesEditsWhileTextIsUnsavedAndAllowsThemAfterwards() async throws {
        let fixture = try await AgentToolboxFixture()
        let session = try await openNote(in: fixture)
        session.text = "Typed"

        for (tool, arguments) in [
            (AgentToolName.appendToNote, ["text": "Nara"]), (.updateNote, ["text": "Nara"]),
            (.updateNote, ["title": "Trips"]), (.deleteNote, [:])
        ] {
            await #expect(throws: AgentToolError.noteInUse) {
                _ = try await fixture.call(tool, arguments.merging(["note_id": "Trip.md"]) { _, new in new })
            }
        }
        #expect(session.text == "Typed")

        await session.flush()
        try await append("Nara", in: fixture)
        #expect(session.text == "Typed\nNara\n")
    }

    @Test func refusesEditsForAWhileAfterTyping() async throws {
        let fixture = try await AgentToolboxFixture()
        let session = try await openNote(in: fixture, typingPause: .seconds(60))
        try await append("Nara", in: fixture)
        session.text = "Typed"
        await session.flush()

        await #expect(throws: AgentToolError.noteInUse) { try await append("Osaka", in: fixture) }
    }

    @Test func refusesEditsDuringTextConversionOpeningAndDialogs() async throws {
        var isShowingDialog = false
        let fixture = try await AgentToolboxFixture(isShowingDialog: { isShowingDialog })
        let session = try await openNote(in: fixture)

        session.hasPendingInput = { true }
        await #expect(throws: AgentToolError.noteInUse) { try await append("Nara", in: fixture) }
        session.hasPendingInput = { false }

        isShowingDialog = true
        await #expect(throws: AgentToolError.noteInUse) { try await append("Nara", in: fixture) }
        isShowingDialog = false

        let opening = NoteEditingSession(url: session.url, library: fixture.library)
        await #expect(throws: AgentToolError.noteInUse) { try await append("Nara", in: fixture) }
        await opening.load()

        try await append("Nara", in: fixture)
        #expect(session.text == "Kyoto\nNara\n")
        #expect(opening.text == "Kyoto\nNara\n")
    }

    @Test func keepsWhatThePersonTypesDuringAnEdit() async throws {
        let fixture = try await AgentToolboxFixture()
        let session = try await openNote(in: fixture)

        await #expect(throws: AgentToolError.noteEditedMeanwhile) {
            _ = try await fixture.library.editFromOutside(session.url, isShowingDialog: {
                Task { session.text = "Typed" }
                return false
            }, { _ in
                Thread.sleep(forTimeInterval: 0.2)
                return "From an agent"
            })
        }

        #expect(session.text == "Typed")
        #expect(await session.flush())
        #expect(session.conflictedCopyURL == nil)
        #expect(try String(contentsOf: session.url, encoding: .utf8) == "Typed")
        try await append("Nara", in: fixture)
        #expect(session.text == "Typed\nNara\n")
    }

    @Test func openNotesFollowRenamesAndDeletion() async throws {
        let fixture = try await AgentToolboxFixture()
        let session = try await openNote(in: fixture)

        _ = try await fixture.call(.updateNote, ["note_id": "Trip.md", "title": "Trips"])
        #expect(session.title == "Trips")
        session.text = "Typed"
        #expect(await session.flush())

        _ = try await fixture.call(.deleteNote, ["note_id": "Trips.md"])
        #expect(session.isClosed)
        #expect(fixture.library.notes.isEmpty)
    }

    @Test func keepsWhatThePersonTypesDuringARename() async throws {
        let fixture = try await AgentToolboxFixture()
        let session = try await openNote(in: fixture)
        let oldURL = session.url

        let renamed = try await fixture.library.editFromOutside(oldURL, renamingTo: "Trips", isShowingDialog: {
            Task { session.text = "Typed" }
            return false
        }, nil)

        #expect(session.url == renamed.url)
        #expect(session.text == "Typed")
        #expect(await session.flush())
        #expect(try String(contentsOf: renamed.url, encoding: .utf8) == "Typed")
        #expect(!FileManager.default.fileExists(atPath: oldURL.path(percentEncoded: false)))
    }

    @Test func typingBetweenNewTextAndANewTitleStopsNeither() async throws {
        let fixture = try await AgentToolboxFixture()
        let session = try await openNote(in: fixture)
        let oldURL = session.url
        session.hasPendingInput = {
            if (try? String(contentsOf: oldURL, encoding: .utf8)) == "Nara\n" {
                Task { session.text += "Typed" }
            }
            return false
        }

        let updated = try await fixture.call(
            .updateNote, ["note_id": "Trip.md", "text": "Nara", "title": "Trips"]
        )

        #expect(updated["id"] as? String == "Trips.md")
        #expect(updated["text"] as? String == "Nara\n")
        session.hasPendingInput = { false }
        #expect(await session.flush())
        #expect(session.title == "Trips")
        #expect(try String(contentsOf: session.url, encoding: .utf8) == "Nara\nTyped")
    }

    @Test func bringsBackANoteThePersonTypesInWhileItIsDeleted() async throws {
        let fixture = try await AgentToolboxFixture()
        let session = try await openNote(in: fixture)

        await #expect(throws: AgentToolError.noteEditedMeanwhile) {
            try await fixture.library.moveToTrashFromOutside(session.url, isShowingDialog: {
                Task { session.text = "Typed" }
                return false
            })
        }

        #expect(!session.isClosed)
        #expect(await session.flush())
        #expect(try String(contentsOf: session.url, encoding: .utf8) == "Typed")
        #expect(fixture.library.trashedNotes.isEmpty)
    }
}
