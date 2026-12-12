import Foundation

public struct NoteFileStore: Sendable, Hashable {
    public static let trashFolderName = ".trash"
    public static let assetsFolderName = "assets"

    public let rootURL: URL
    private let canonicalRootPath: String

    public init(rootURL: URL) {
        let standardized = rootURL.standardizedFileURL
        self.rootURL = standardized
        self.canonicalRootPath = Self.canonicalPath(of: standardized)
    }

    public var trashURL: URL {
        rootURL.appending(path: Self.trashFolderName, directoryHint: .isDirectory)
    }

    public var assetsURL: URL {
        rootURL.appending(path: Self.assetsFolderName, directoryHint: .isDirectory)
    }

    @concurrent
    public func notes() async throws -> [NoteFile] {
        try listNoteFiles(in: rootURL, relativeTo: rootURL)
    }

    public func relativePath(of url: URL) -> String? {
        relativePath(of: url, underCanonicalBase: canonicalRootPath)
    }

    public func isNoteURL(_ url: URL) -> Bool {
        guard NoteFileNaming.noteExtensions.contains(url.pathExtension.lowercased()),
              let relativePath = relativePath(of: url) else {
            return false
        }
        let folders = relativePath.split(separator: "/").dropLast()
        return !folders.contains { $0.hasPrefix(".") || $0 == Self.assetsFolderName }
            && !url.lastPathComponent.hasPrefix(".")
    }

    func relativePath(of url: URL, under baseURL: URL) -> String? {
        let basePath = baseURL == rootURL ? canonicalRootPath : Self.canonicalPath(of: baseURL)
        return relativePath(of: url, underCanonicalBase: basePath)
    }

    private func relativePath(of url: URL, underCanonicalBase basePath: String) -> String? {
        let prefix = basePath + "/"
        let standardizedPath = Self.normalizedPath(url.standardizedFileURL.path(percentEncoded: false))
        if standardizedPath.hasPrefix(prefix) {
            return String(standardizedPath.dropFirst(prefix.count))
        }
        let resolvedPath = Self.canonicalPath(of: url)
        guard resolvedPath.hasPrefix(prefix) else {
            return nil
        }
        return String(resolvedPath.dropFirst(prefix.count))
    }

    func ensureDirectoryExists(_ url: URL) throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    private static func canonicalPath(of url: URL) -> String {
        normalizedPath(url.standardizedFileURL.resolvingSymlinksInPath().path(percentEncoded: false))
    }

    private static func normalizedPath(_ rawPath: String) -> String {
        var path = rawPath
        if path.hasPrefix("/private/") {
            path.removeFirst("/private".count)
        }
        while path.count > 1, path.hasSuffix("/") {
            path.removeLast()
        }
        return path
    }
}
