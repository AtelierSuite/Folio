import Foundation

/// Edits by AI apps, kept apart from what the person is doing in the same note.
extension NotesLibrary {
    /// Replaces the text, the title or both as one edit, so nobody can start typing in between.
    func editFromOutside(
        _ url: URL, renamingTo title: String? = nil, isShowingDialog: () -> Bool,
        _ transform: (@Sendable (String) -> String)?
    ) async throws -> Note {
        try await claimForOutsideEdit(url, isShowingDialog: isShowingDialog) { sessions in
            let note = if let transform {
                try await replaceText(of: url, openIn: sessions, transform)
            } else {
                try await read(url)
            }
            guard let title else { return note }
            do {
                let newURL = try await renameClaimedNote(url, to: title, openIn: sessions)
                return Note(url: newURL, modifiedDate: note.modifiedDate, text: note.text)
            } catch {
                throw transform == nil ? error : AgentToolError.noteNotRenamed
            }
        }
    }

    func moveToTrashFromOutside(_ url: URL, isShowingDialog: () -> Bool) async throws {
        try await claimForOutsideEdit(url, isShowingDialog: isShowingDialog) { sessions in
            let store = try requireStore()
            // Moving a note that isn't downloaded would leave its text behind.
            _ = try await NoteFileStore.coordinatedData(at: url)
            let trashedURL = try await store.moveToTrash(url)
            moveLinks(from: url, to: trashedURL)
            let sessions = currentSessions(on: url, including: sessions)
            guard !sessions.contains(where: \.hasUnsavedInput) else {
                // The client may be gone by now, and the note still has to come back.
                let restoredURL = try? await FileCoordination.$cancelsWritesWithTask.withValue(false) {
                    try await restore(trashedURL)
                }
                currentSessions(on: url, including: sessions).forEach { $0.didMove(to: restoredURL ?? url) }
                throw AgentToolError.noteEditedMeanwhile
            }
            sessions.forEach { $0.didMoveToTrash() }
            await refresh()
        }
    }

    private func replaceText(
        of url: URL, openIn sessions: [NoteEditingSession], _ transform: @escaping @Sendable (String) -> String
    ) async throws -> Note {
        let note = try await requireStore().edit(url, transform)
        patchSavedNote(note)
        let editedSessions = sessions.filter(\.hasUnsavedInput)
        guard editedSessions.isEmpty else {
            editedSessions.forEach { $0.keepText(over: note) }
            throw AgentToolError.noteEditedMeanwhile
        }
        sessions.forEach { $0.show(note) }
        return note
    }

    /// Text typed meanwhile stays in the editor and is saved under the new name.
    private func renameClaimedNote(
        _ url: URL, to title: String, openIn sessions: [NoteEditingSession]
    ) async throws -> URL {
        let newURL = try await requireStore().rename(url, to: title)
        moveLinks(from: url, to: newURL)
        currentSessions(on: url, including: sessions).forEach { $0.didMove(to: newURL) }
        await refresh()
        return newURL
    }

    /// Adds the sessions opened since the edit began, which wait for it to finish.
    private func currentSessions(
        on url: URL, including sessions: [NoteEditingSession]
    ) -> [NoteEditingSession] {
        openSessions.allObjects.filter { session in
            !session.isClosed && (session.url.isSameFile(as: url) || sessions.contains { $0 === session })
        }
    }

    func waitForOutsideEdit(of url: URL) async {
        while let edit = outsideEdits.first(where: { $0.url.isSameFile(as: url) }) {
            await edit.waitUntilFinished()
        }
    }

    private func claimForOutsideEdit<Value>(
        _ url: URL, isShowingDialog: () -> Bool, _ edit: ([NoteEditingSession]) async throws -> Value
    ) async throws -> Value {
        await waitForOutsideEdit(of: url)
        try Task.checkCancellation()
        let sessions = openSessions.allObjects.filter { !$0.isClosed && $0.url.isSameFile(as: url) }
        guard sessions.isEmpty || !isShowingDialog(), !sessions.contains(where: \.isInUse) else {
            throw AgentToolError.noteInUse
        }
        let claim = OutsideNoteEdit(url: url)
        outsideEdits.append(claim)
        defer {
            outsideEdits.removeAll { $0 === claim }
            claim.finish()
        }
        return try await edit(sessions)
    }
}

extension URL {
    /// Also true for two paths to one file, such as ones that differ only in case.
    fileprivate func isSameFile(as other: URL) -> Bool {
        guard standardizedFileURL != other.standardizedFileURL else { return true }
        guard let number = fileNumber, let otherNumber = other.fileNumber else { return false }
        return number == otherNumber
    }

    private var fileNumber: Int? {
        let path = standardizedFileURL.path(percentEncoded: false)
        return try? FileManager.default.attributesOfItem(atPath: path)[.systemFileNumber] as? Int
    }
}
