import Foundation
import Testing
@testable import Planner

extension NotesStorageSettings {
    /// Settings that already point at `folder`, so starting a library never opens the user's own notes.
    static func usingFolder(_ folder: URL) throws -> NotesStorageSettings {
        let suiteName = "PlannerTests.\(UUID().uuidString)"
        let settings = NotesStorageSettings(defaults: try #require(UserDefaults(suiteName: suiteName)))
        settings.mode = .customFolder
        settings.folderBookmark = try SecurityScopedFolder(url: folder).bookmarkData()
        return settings
    }
}
