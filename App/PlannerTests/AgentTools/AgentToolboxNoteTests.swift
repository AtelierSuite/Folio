import Foundation
import Testing
@testable import Planner

@MainActor
struct AgentToolboxNoteTests {
    @Test func editsKeepFrontMatterAndReturnTheBody() async throws {
        let fixture = try await AgentToolboxFixture()
        let note = try await fixture.library.createNote(titled: "Trip", text: "---\ntags: [travel]\n---\nKyoto\n")

        let edited = try await fixture.call(.updateNote, ["note_id": "Trip.md", "text": "Nara", "title": "Trips"])

        #expect(edited["id"] as? String == "Trips.md")
        #expect(edited["text"] as? String == "Nara\n")
        #expect(edited["tags"] as? [String] == ["travel"])
        #expect(!FileManager.default.fileExists(atPath: note.url.path(percentEncoded: false)))
    }

    @Test func searchesNoteText() async throws {
        let fixture = try await AgentToolboxFixture()
        _ = try await fixture.call(.createNote, ["title": "Groceries", "text": "- Eggs"])
        _ = try await fixture.call(.createNote, ["title": "Ideas", "text": "Paint the fence"])

        #expect(try await fixture.titles(.listNotes, ["query": "eggs"]) == ["Groceries"])
        #expect(try await Set(fixture.titles(.listNotes)) == ["Groceries", "Ideas"])
    }

    @Test func readingADailyNoteNeverCreatesIt() async throws {
        let fixture = try await AgentToolboxFixture()

        #expect(try await fixture.call(.getDailyNote)["note"] == nil)
        let added = try await fixture.call(.appendToDailyNote, ["text": "Called the bank"])

        #expect((added["text"] as? String)?.contains("Called the bank") == true)
        #expect(try await fixture.call(.getDailyNote)["note"] != nil)
    }

    @Test(arguments: ["../Secret.md", "Missing.md", "/etc/hosts", "Notes/../../Secret.md"])
    func neverLeavesTheNotesFolder(identifier: String) async throws {
        let fixture = try await AgentToolboxFixture()
        let root = try #require(fixture.library.store?.rootURL)
        try Data("Secret".utf8).write(to: root.deletingLastPathComponent().appending(path: "Secret.md"))

        await #expect(throws: PlannerIntentError.noteNotFound) {
            _ = try await fixture.call(.getNote, ["note_id": identifier])
        }
    }
}
