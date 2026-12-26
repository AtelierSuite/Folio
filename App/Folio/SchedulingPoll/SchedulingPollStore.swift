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
        for poll in polls {
            if let link = poll.remoteLink, let hostToken = poll.hostToken {
                PollHostTokenStore.save(hostToken, forPollID: link.id)
            }
        }
    }

    func poll(containing reference: CalendarItemReference) -> SchedulingPoll? {
        polls.last { $0.contains(reference) }
    }

    func poll(forLinkID linkID: String) -> SchedulingPoll? {
        polls.last { $0.remoteLink?.id == linkID }
    }

    func poll(for event: CalendarEvent) -> SchedulingPoll? {
        if let local = poll(containing: event.reference) {
            return local
        }
        if let link = event.url.flatMap(PollDeepLink.parse) {
            return poll(forLinkID: link.id)
        }
        return nil
    }

    func activePoll(containing reference: CalendarItemReference) -> SchedulingPoll? {
        polls.last { $0.confirmedHoldID == nil && $0.contains(reference) }
    }

    func activePoll(for event: CalendarEvent) -> SchedulingPoll? {
        if let local = activePoll(containing: event.reference) {
            return local
        }
        if let link = event.url.flatMap(PollDeepLink.parse),
           let matched = poll(forLinkID: link.id),
           matched.confirmedHoldID == nil {
            return matched
        }
        return nil
    }

    func isActiveHoldEvent(_ event: CalendarEvent) -> Bool {
        if activePoll(for: event) != nil {
            return true
        }
        if let link = event.url.flatMap(PollDeepLink.parse),
           PollHostTokenStore.token(forPollID: link.id) != nil {
            return true
        }
        return false
    }

    func poll(withID identifier: UUID) -> SchedulingPoll? {
        polls.first { $0.id == identifier }
    }

    func hostToken(for poll: SchedulingPoll) -> String? {
        if let token = poll.hostToken {
            return token
        }
        if let linkID = poll.remoteLink?.id {
            return PollHostTokenStore.token(forPollID: linkID)
        }
        return nil
    }

    func save(_ poll: SchedulingPoll) {
        if let index = polls.firstIndex(where: { $0.id == poll.id }) {
            polls[index] = poll
        } else {
            polls.append(poll)
        }
        if let link = poll.remoteLink, let hostToken = poll.hostToken {
            PollHostTokenStore.save(hostToken, forPollID: link.id)
        }
        persist()
    }

    func remove(_ poll: SchedulingPoll) {
        polls.removeAll { $0.id == poll.id }
        if let link = poll.remoteLink {
            PollHostTokenStore.delete(forPollID: link.id)
        }
        persist()
    }

    func reconstructPoll(
        from remote: DecryptedRemotePoll,
        hostToken: String,
        store: CalendarStore,
        finalizeIfConfirmed: Bool = true
    ) async -> SchedulingPoll {
        let existing = poll(forLinkID: remote.link.id)
        let reconstructed = await PollCalendarCoordinator.reconstructPoll(
            from: remote,
            hostToken: hostToken,
            store: store,
            existing: existing,
            finalizeIfConfirmed: finalizeIfConfirmed
        )
        save(reconstructed)
        return reconstructed
    }

    func mapResponses(from remote: DecryptedRemotePoll, holds: [PollHold]) -> [PollRespondent] {
        PollCalendarCoordinator.mapResponses(from: remote, holds: holds)
    }

    func confirmedHold(from remote: DecryptedRemotePoll, holds: [PollHold]) -> PollHold? {
        PollCalendarCoordinator.confirmedHold(from: remote, holds: holds)
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(polls) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }
}
