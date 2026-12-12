import Foundation

extension NotesLibrary {
    static let unusedAssetGrace: TimeInterval = 7 * 24 * 60 * 60
    static let fileIndexingDelay = Duration.seconds(2)

    private struct ListedNote {
        let path: String
        let file: NoteFile
        let isTrashed: Bool
    }

    func scheduleFileIndexing() {
        fileIndexingTask?.cancel()
        fileIndexingTask = Task {
            try? await Task.sleep(for: Self.fileIndexingDelay)
            guard !Task.isCancelled else { return }
            await indexFiles()
        }
    }

    /// Reads only notes that are on the device and changed since this device last read them, then removes images
    /// no note has mentioned for `unusedAssetGrace`.
    func indexFiles(now: Date = .now) async {
        guard hasCompleteListing, status == .ready, !isMigrating, let location = indexLocation, let store else {
            return
        }
        let trashPrefix = "\(NoteFileStore.trashFolderName)/"
        let listed = notes.map { ListedNote(path: $0.relativePath, file: $0, isTrashed: false) }
            + trashedNotes.map { ListedNote(path: trashPrefix + $0.relativePath, file: $0, isTrashed: true) }
        var states = index.fileStates(in: location)
        var updates: [String: NoteFileState] = [:]
        for note in listed {
            if let state = states[note.path], state.modifiedDate == note.file.modifiedDate,
               state.isTrashed == note.isTrashed {
                continue
            }
            guard !Task.isCancelled, let read = await store.readIfDownloaded(note.file) else { continue }
            let referencedNames = await Self.referencedNames(in: read.text)
            guard !Task.isCancelled else { return }
            let newState = NoteFileState(
                modifiedDate: read.modifiedDate,
                isTrashed: note.isTrashed,
                referencedNames: referencedNames
            )
            updates[note.path] = newState
            states[note.path] = newState
        }
        if !updates.isEmpty {
            index.recordFiles(updates, in: location)
        }
        let listedPaths = Set(listed.map(\.path))
        if states.keys.contains(where: { !listedPaths.contains($0) }) {
            index.keepFiles(listedPaths, in: location)
            states = states.filter { listedPaths.contains($0.key) }
        }
        let isComplete = listed.allSatisfy { note in
            note.file.isDownloaded && states[note.path] != nil
        }
        if isComplete {
            await removeUnusedAssets(in: store, location: location, states: states, now: now)
        }
    }

    @concurrent
    private nonisolated static func referencedNames(in text: String) async -> [String] {
        MarkdownFileNames.names(in: text).sorted()
    }

    private func removeUnusedAssets(
        in store: NoteFileStore,
        location: String,
        states: [String: NoteFileState],
        now: Date
    ) async {
        let used = Set(states.values.flatMap(\.referencedNames))
        let prefix = "asset:\(location)/"
        var unusedKeys = Set<String>()
        for name in await store.assetFileNames() where !used.contains(name.lowercased()) {
            let key = prefix + name
            unusedKeys.insert(key)
            if now.timeIntervalSince(index.markMissing(key, at: now)) >= Self.unusedAssetGrace,
               (try? await store.deleteAsset(named: name)) != nil {
                unusedKeys.remove(key)
            }
        }
        index.clearMissing(withPrefix: prefix, except: unusedKeys)
    }
}
