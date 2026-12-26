import Foundation

public struct NotesMigrationSummary: Hashable, Sendable {
    public var copiedFileCount = 0
    public var skippedDuplicateCount = 0
    public var renamedFileCount = 0
    /// Where each file ended up, keyed by its path before the move.
    var destinationPaths: [String: String] = [:]

    public init() {}
}
