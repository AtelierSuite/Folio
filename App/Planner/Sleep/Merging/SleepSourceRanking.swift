import Foundation

public struct SleepSourceRanking: Sendable {
    public let preferredSourceIdentifier: String?

    public init(preferredSourceIdentifier: String? = nil) {
        self.preferredSourceIdentifier = preferredSourceIdentifier
    }

    public func ranked(_ sources: some Sequence<SleepSource>) -> [SleepSource] {
        Set(sources).sorted(by: isRankedHigher)
    }

    public func isRankedHigher(_ lhs: SleepSource, than rhs: SleepSource) -> Bool {
        let lhsPreferred = lhs.id == preferredSourceIdentifier
        let rhsPreferred = rhs.id == preferredSourceIdentifier
        if lhsPreferred != rhsPreferred { return lhsPreferred }
        if lhs.kind != rhs.kind { return lhs.kind < rhs.kind }
        if lhs.name != rhs.name { return lhs.name < rhs.name }
        return lhs.id < rhs.id
    }
}
