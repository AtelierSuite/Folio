import Foundation
import Testing
@testable import Planner

@MainActor
struct AgentToolboxUndownloadedNoteTests {
    @Test(arguments: [
        (AgentToolName.getNote, [:], "Trip.md", "Kyoto"),
        (.appendToNote, ["text": "Nara"], "Trip.md", "Kyoto\nNara\n"),
        (.updateNote, ["title": "Trips"], "Trips.md", "Kyoto"),
        (.deleteNote, [:], ".trash/Trip.md", "Kyoto")
    ])
    func downloadsTheNoteFirst(
        tool: AgentToolName, arguments: [String: String], resultingPath: String, resultingText: String
    ) async throws {
        let fixture = try await AgentToolboxFixture()
        let root = try #require(fixture.library.store?.rootURL)
        let cloud = try PlaceholderDownloader(text: "Kyoto", noteURL: root.appending(path: "Trip.md"))
        defer { cloud.stop() }
        await fixture.library.refresh()
        #expect(try await fixture.titles(.listNotes) == ["Trip"])

        _ = try await fixture.call(tool, arguments.merging(["note_id": "Trip.md"]) { _, new in new })

        #expect(try String(contentsOf: root.appending(path: resultingPath), encoding: .utf8) == resultingText)
    }

    @Test func aNoteWhoseTextCannotBeReadIsNotDeleted() async throws {
        let fixture = try await AgentToolboxFixture()
        let note = try await fixture.library.createNote(titled: "Trip", text: "Kyoto")
        let path = note.url.path(percentEncoded: false)
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: path)

        await #expect(throws: (any Error).self) {
            _ = try await fixture.call(.deleteNote, ["note_id": "Trip.md"])
        }

        #expect(FileManager.default.fileExists(atPath: path))
        #expect(fixture.library.trashedNotes.isEmpty)
    }

    @Test func aPlaceholderGivesNoWayOutOfTheFolder() async throws {
        let directory = try TemporaryDirectory()
        let root = try directory.makeSubdirectory("Vault")
        let outside = try directory.makeSubdirectory("Outside")
        try directory.write("", to: "Outside/.Secret.md.icloud")
        try directory.write("", to: "Vault/.trash/.Old.md.icloud")
        try directory.write("", to: "Vault/.Dangling.md.icloud")
        for (link, target) in [
            ("Linked", outside), (".Link.md.icloud", outside.appending(path: ".Secret.md.icloud")),
            ("Dangling.md", outside.appending(path: "Missing.md"))
        ] {
            try FileManager.default.createSymbolicLink(at: root.appending(path: link), withDestinationURL: target)
        }
        let store = NoteFileStore(rootURL: root)

        for path in ["Linked/Secret.md", ".trash/Old.md", "Link.md", "Dangling.md", ".Dangling.md.icloud"] {
            #expect(store.containedNoteURL(root.appending(path: path)) == nil, "\(path)")
        }
    }
}

/// Keeps a note as an iCloud placeholder until something asks to read it.
private final class PlaceholderDownloader: NSObject, NSFilePresenter, @unchecked Sendable {
    let presentedItemURL: URL?
    let presentedItemOperationQueue = OperationQueue()
    private let text: String

    init(text: String, noteURL: URL) throws {
        self.text = text
        presentedItemURL = noteURL
        super.init()
        try Data().write(to: NoteFileNaming.placeholderURL(for: noteURL))
        NSFileCoordinator.addFilePresenter(self)
    }

    func stop() {
        NSFileCoordinator.removeFilePresenter(self)
    }

    func relinquishPresentedItem(toReader reader: @escaping @Sendable ((@Sendable () -> Void)?) -> Void) {
        if let presentedItemURL,
           (try? FileManager.default.removeItem(at: NoteFileNaming.placeholderURL(for: presentedItemURL))) != nil {
            try? Data(text.utf8).write(to: presentedItemURL)
        }
        reader(nil)
    }
}
