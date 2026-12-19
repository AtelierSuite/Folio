import Foundation

public enum NoteSortOrder: String, CaseIterable, Identifiable, Sendable {
    case dateModified
    case dateAdded
    case title

    public static let storageKey = "Notes.SortOrder"

    public var id: Self { self }

    public func date(of file: NoteFile) -> Date {
        switch self {
        case .dateModified, .title: file.modifiedDate
        case .dateAdded: file.createdDate
        }
    }

    public func sorted(_ files: [NoteFile]) -> [NoteFile] {
        files.sorted { first, second in
            if self == .title {
                let comparison = first.title.localizedStandardCompare(second.title)
                if comparison != .orderedSame {
                    return comparison == .orderedAscending
                }
            } else if date(of: first) != date(of: second) {
                return date(of: first) > date(of: second)
            }
            return first.relativePath.localizedStandardCompare(second.relativePath) == .orderedAscending
        }
    }
}
