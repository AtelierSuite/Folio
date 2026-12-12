import Foundation
import SwiftData

public struct NoteFileState: Hashable, Sendable {
    public let modifiedDate: Date
    public let isTrashed: Bool
    public let referencedNames: [String]
}

extension NoteIndexStore {
    public func fileStates(in location: String) -> [String: NoteFileState] {
        Dictionary(
            fileRecords(in: location).map { record in
                (
                    record.relativePath,
                    NoteFileState(
                        modifiedDate: record.modifiedDate,
                        isTrashed: record.isTrashed,
                        referencedNames: record.referencedNames
                    )
                )
            },
            uniquingKeysWith: { first, _ in first }
        )
    }

    public func recordFile(_ path: String, in location: String, state: NoteFileState) {
        recordFiles([path: state], in: location)
    }

    public func recordFiles(_ updates: [String: NoteFileState], in location: String) {
        guard !updates.isEmpty else { return }
        let existing: [String: [NoteFileRecord]]
        if updates.count == 1, let singlePath = updates.keys.first {
            existing = [singlePath: fileRecords(forPath: singlePath, in: location)]
        } else {
            existing = Dictionary(grouping: fileRecords(in: location), by: \.relativePath)
        }
        for (path, state) in updates {
            let records = existing[path] ?? []
            if let record = records.first {
                record.modifiedDate = state.modifiedDate
                record.isTrashed = state.isTrashed
                record.referencedNames = state.referencedNames
                records.dropFirst().forEach(context.delete)
            } else {
                context.insert(NoteFileRecord(
                    location: location, relativePath: path, isTrashed: state.isTrashed,
                    modifiedDate: state.modifiedDate, referencedNames: state.referencedNames
                ))
            }
        }
        save()
    }

    /// Forgets every note of `location` that isn't among `paths`, such as notes deleted elsewhere.
    public func keepFiles(_ paths: Set<String>, in location: String) {
        for record in fileRecords(in: location) where !paths.contains(record.relativePath) {
            context.delete(record)
        }
        if context.hasChanges {
            save()
        }
    }

    private func fileRecords(in location: String) -> [NoteFileRecord] {
        (try? context.fetch(FetchDescriptor<NoteFileRecord>(predicate: #Predicate { $0.location == location }))) ?? []
    }

    private func fileRecords(forPath path: String, in location: String) -> [NoteFileRecord] {
        (try? context.fetch(FetchDescriptor<NoteFileRecord>(
            predicate: #Predicate { $0.location == location && $0.relativePath == path }
        ))) ?? []
    }
}
