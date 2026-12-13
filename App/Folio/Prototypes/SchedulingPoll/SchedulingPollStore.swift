import Foundation
import Observation
import Planner

@MainActor
@Observable
final class SchedulingPollStore {
    static let shared = SchedulingPollStore()
    private static let storageKey = "SchedulingPollPrototype.Polls"

    private(set) var polls: [SchedulingPoll]

    private init() {
        let data = UserDefaults.standard.data(forKey: Self.storageKey)
        polls = data.flatMap { try? JSONDecoder().decode([SchedulingPoll].self, from: $0) } ?? []
    }

    func poll(containing reference: CalendarItemReference) -> SchedulingPoll? {
        polls.last { $0.contains(reference) }
    }

    func activePoll(containing reference: CalendarItemReference) -> SchedulingPoll? {
        polls.last { $0.confirmedHoldID == nil && $0.contains(reference) }
    }

    func poll(withID identifier: UUID) -> SchedulingPoll? {
        polls.first { $0.id == identifier }
    }

    func save(_ poll: SchedulingPoll) {
        if let index = polls.firstIndex(where: { $0.id == poll.id }) {
            polls[index] = poll
        } else {
            polls.append(poll)
        }
        persist()
    }

    func remove(_ poll: SchedulingPoll) {
        polls.removeAll { $0.id == poll.id }
        persist()
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(polls) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }
}
