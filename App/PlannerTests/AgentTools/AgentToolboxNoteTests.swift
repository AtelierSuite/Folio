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

    @Test(arguments: [
        "../Secret.md", "Missing.md", "/etc/hosts", "Notes/../../Secret.md",
        ".trash/Old.md", "Link.md", "Linked/Secret.md", "Hidden.md", "./Plain.md"
    ])
    func neverLeavesTheNotesFolder(identifier: String) async throws {
        let fixture = try await AgentToolboxFixture()
        let root = try #require(fixture.library.store?.rootURL)
        let outside = root.deletingLastPathComponent().appending(path: "Outside")
        let trash = root.appending(path: ".trash")
        for folder in [outside, trash] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        for url in [
            root.deletingLastPathComponent().appending(path: "Secret.md"), outside.appending(path: "Secret.md"),
            trash.appending(path: "Old.md"), root.appending(path: "Plain.md")
        ] {
            try Data("Secret".utf8).write(to: url)
        }
        for (link, target) in [
            ("Link.md", outside.appending(path: "Secret.md")), ("Linked", outside),
            ("Hidden.md", trash.appending(path: "Old.md"))
        ] {
            try FileManager.default.createSymbolicLink(at: root.appending(path: link), withDestinationURL: target)
        }

        await #expect(throws: PlannerIntentError.noteNotFound) {
            _ = try await fixture.call(.getNote, ["note_id": identifier])
        }
        await #expect(throws: PlannerIntentError.noteNotFound) {
            _ = try await fixture.call(.updateNote, ["note_id": identifier, "text": "Changed"])
        }
        await fixture.library.refresh()
        #expect(try await fixture.titles(.listNotes, ["query": "secret"]) == ["Plain"])
    }

    @Test func neverCreatesADailyNoteThroughALinkOutOfTheFolder() async throws {
        let fixture = try await AgentToolboxFixture()
        let root = try #require(fixture.library.store?.rootURL)
        let outside = root.deletingLastPathComponent().appending(path: "Outside")
        try FileManager.default.createDirectory(at: outside, withIntermediateDirectories: true)
        let folder = try #require(DailyNoteNaming.relativePath(for: .now).split(separator: "/").first)
        try FileManager.default.createSymbolicLink(
            at: root.appending(path: String(folder)), withDestinationURL: outside
        )

        await #expect(throws: PlannerIntentError.notesUnavailable) {
            _ = try await fixture.call(.appendToDailyNote, ["text": "Hello"])
        }
        #expect(try FileManager.default.contentsOfDirectory(atPath: outside.path(percentEncoded: false)).isEmpty)
    }

    @Test func simultaneousAppendsAreAllKept() async throws {
        let fixture = try await AgentToolboxFixture()
        _ = try await fixture.call(.createNote, ["title": "Log"])

        let appends = (0..<20).map { number in
            Task { try await fixture.call(.appendToNote, ["note_id": "Log.md", "text": "Line \(number)"]).count }
        }
        for append in appends {
            _ = try await append.value
        }

        let text = try #require(try await fixture.call(.getNote, ["note_id": "Log.md"])["text"] as? String)
        #expect(Set(text.split(separator: "\n").map(String.init)) == Set((0..<20).map { "Line \($0)" }))
        #expect(fixture.library.notes.count == 1)
    }

    @Test func readsTheDayInTheTimeZoneTheUserIsInNow() async throws {
        var calendar = Fixtures.calendar
        let fixture = try await AgentToolboxFixture(calendar: { calendar })
        #expect(try await fixture.call(.appendToDailyNote, ["text": "A"])["id"] as? String == "Daily/2026-10-29.md")

        calendar.timeZone = try #require(TimeZone(identifier: "Pacific/Kiritimati"))

        #expect(try await fixture.call(.listCalendars)["time_zone"] as? String == "Pacific/Kiritimati")
        #expect(try await fixture.call(.getDailyNote)["note"] == nil)
        #expect(try await fixture.call(.appendToDailyNote, ["text": "B"])["id"] as? String == "Daily/2026-10-30.md")
        let event = try await fixture.call(.createEvent, ["title": "Lunch", "start": "2026-11-02T12:00"])
        #expect(event["start"] as? String == "2026-11-02T12:00:00+14:00")
        #expect(fixture.source.currentEvents.first?.startDate == Fixtures.date(2026, 11, 1, hour: 22))
    }

    @Test func limitsListsAndStillCountsEverything() async throws {
        let fixture = try await AgentToolboxFixture()
        for number in 1...3 {
            _ = try await fixture.call(.createNote, ["title": "Note \(number)", "text": "Eggs"])
        }

        for arguments in [["limit": 2], ["limit": 2, "query": "eggs"]] as [[String: Any]] {
            let listed = try await fixture.call(.listNotes, arguments)
            #expect((listed["items"] as? [Any])?.count == 2)
            #expect(listed["total"] as? Int == 3)
        }
    }
}
