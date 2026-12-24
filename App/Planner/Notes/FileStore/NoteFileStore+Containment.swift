import Foundation

extension NoteFileStore {
    /// Where the note at `url` really is once links are followed, or nil when that is outside the notes folder,
    /// hidden, or not a note.
    func containedNoteURL(_ url: URL) -> URL? {
        guard isNoteURL(url), let realURL = Self.realFileURL(of: url),
              isNoteURL(realURL), let path = relativePath(of: realURL) else {
            return nil
        }
        return rootURL.appending(path: path)
    }

    @concurrent
    func containedNote(at url: URL) async -> URL? {
        containedNoteURL(url)
    }

    @concurrent
    func containedNotes(among files: [NoteFile]) async throws -> [NoteFile] {
        try files.filter { file in
            try Task.checkCancellation()
            return containedNoteURL(file.url) != nil
        }
    }

    @concurrent
    func entities(
        for files: [NoteFile], where isIncluded: @Sendable (NoteEntity) -> Bool
    ) async throws -> [NoteEntity] {
        var found: [NoteEntity] = []
        for file in files {
            try Task.checkCancellation()
            let entity = await entity(for: file)
            if isIncluded(entity) { found.append(entity) }
        }
        return found
    }

    /// Whether a note that doesn't exist yet would be created inside the notes folder.
    func canCreateNote(atRelativePath path: String) -> Bool {
        let url = rootURL.appending(path: path)
        guard isNoteURL(url) else { return false }
        var folder = url.deletingLastPathComponent()
        var missing: [String] = []
        while Self.realURL(of: folder) == nil, folder.pathComponents.count > 1 {
            guard !Self.isLink(folder) else { return false }
            missing.insert(folder.lastPathComponent, at: 0)
            folder.deleteLastPathComponent()
        }
        guard !Self.isLink(url), let realFolder = Self.realURL(of: folder) else { return false }
        return isNoteURL((missing + [url.lastPathComponent]).reduce(realFolder) { $0.appending(path: $1) })
    }

    private static func realURL(of url: URL) -> URL? {
        guard let path = realpath(url.path(percentEncoded: false), nil) else { return nil }
        defer { free(path) }
        return URL(filePath: String(cString: path))
    }

    private static func realFileURL(of url: URL) -> URL? {
        guard let realURL = realURL(of: url) else { return undownloadedURL(of: url) }
        return isFile(realURL) ? realURL : nil
    }

    /// iCloud keeps either the real name or a hidden placeholder for a note that isn't on this Mac.
    private static func undownloadedURL(of url: URL) -> URL? {
        guard !isLink(url), isFile(NoteFileNaming.placeholderURL(for: url)) else { return nil }
        return realURL(of: url.deletingLastPathComponent())?.appending(path: url.lastPathComponent)
    }

    private static func isFile(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
    }

    private static func isLink(_ url: URL) -> Bool {
        (try? FileManager.default.destinationOfSymbolicLink(atPath: url.path(percentEncoded: false))) != nil
    }
}
