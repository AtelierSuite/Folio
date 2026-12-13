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
        store: CalendarStore
    ) async -> SchedulingPoll {
        if var existing = poll(forLinkID: remote.link.id) {
            if existing.hostToken == nil {
                existing.hostToken = hostToken
                save(existing)
            }
            return existing
        }

        let dates = remote.payload.options.map(\.startDate).sorted()
        var matchingEvents: [CalendarEvent] = []
        if let earliest = dates.first, let latest = dates.last {
            let start = earliest.addingTimeInterval(-86_400)
            let end = latest.addingTimeInterval(remote.payload.duration + 86_400)
            let fetchedEvents = await store.backgroundEvents(in: DateInterval(start: start, end: end))
            matchingEvents = fetchedEvents.filter { event in
                event.url.flatMap(PollDeepLink.parse)?.id == remote.link.id
            }
        }

        let holds: [PollHold] = remote.payload.options.map { option in
            let matchedEvent = matchingEvents.first {
                abs($0.startDate.timeIntervalSince(option.startDate)) < 60
            }
            let reference = matchedEvent?.reference ?? CalendarItemReference(
                externalIdentifier: nil,
                localIdentifier: "remote-\(remote.link.id)-\(option.id)",
                calendarIdentifier: "",
                title: remote.payload.title,
                startDate: option.startDate
            )
            return PollHold(id: UUID(), startDate: option.startDate, reference: reference)
        }

        let respondents = mapResponses(from: remote, holds: holds)
        let confirmedHoldID = confirmedHold(from: remote, holds: holds)?.id

        let reconstructed = SchedulingPoll(
            id: UUID(),
            title: remote.payload.title,
            duration: remote.payload.duration,
            holds: holds,
            respondents: respondents,
            confirmedHoldID: confirmedHoldID,
            remoteLink: remote.link,
            hostToken: hostToken
        )
        save(reconstructed)
        return reconstructed
    }

    func mapResponses(from remote: DecryptedRemotePoll, holds: [PollHold]) -> [PollRespondent] {
        let optionDates = Dictionary(uniqueKeysWithValues: remote.payload.options.map { ($0.id, $0.startDate) })
        return remote.responses.map { response in
            var answers: [UUID: PollAnswer] = [:]
            for (optionID, answer) in response.answers {
                if let date = optionDates[optionID],
                   let hold = holds.first(where: { abs($0.startDate.timeIntervalSince(date)) < 60 }) {
                    answers[hold.id] = answer
                }
            }
            return PollRespondent(id: UUID(), name: response.name, answers: answers)
        }
    }

    func confirmedHold(from remote: DecryptedRemotePoll, holds: [PollHold]) -> PollHold? {
        guard let confirmedOptionID = remote.payload.confirmedOptionId,
              let option = remote.payload.options.first(where: { $0.id == confirmedOptionID }) else {
            return nil
        }
        return holds.first { abs($0.startDate.timeIntervalSince(option.startDate)) < 60 }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(polls) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }
}
