import Foundation

extension NoteFileStore {
    /// Reads and writes in one coordinated step, so nothing saved in between is lost.
    @concurrent
    func edit(_ url: URL, _ transform: @escaping @Sendable (String) -> String) async throws -> Note {
        try await ensureDownloaded(url)
        try await preserveConflictVersions(of: url)
        let store = self
        return try await FileCoordination.write(at: url, options: .forMerging) { coordinatedURL in
            let note = try store.loadNote(at: coordinatedURL, reportedURL: url)
            let text = transform(note.text)
            guard text != note.text else { return note }
            try Data(text.utf8).write(to: coordinatedURL, options: .atomic)
            return Note(url: url, modifiedDate: store.modificationDate(of: coordinatedURL), text: text)
        }
    }
}
