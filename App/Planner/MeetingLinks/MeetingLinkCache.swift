import Foundation
import Synchronization

/// Cards ask for an event's meeting link on every render, so detection runs once per distinct text.
final class MeetingLinkCache: Sendable {
    static let shared = MeetingLinkCache()

    private static let entryLimit = 1000
    private let entries = Mutex<[MeetingLinkSource: MeetingLink?]>([:])

    func link(for source: MeetingLinkSource) -> MeetingLink? {
        if let cached = entries.withLock({ $0[source] }) {
            return cached
        }
        let detected = MeetingLinkDetector.link(url: source.url, texts: [source.location, source.notes])
        entries.withLock { entries in
            if entries.count >= Self.entryLimit {
                entries.removeAll(keepingCapacity: true)
            }
            entries[source] = .some(detected)
        }
        return detected
    }
}
