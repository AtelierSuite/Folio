import Foundation
import Planner

@MainActor
enum PollHoldWriter {
    static func createHolds(
        for draft: EventDraft,
        poll: PollDraft,
        in store: CalendarStore,
        existingLink: PollLink? = nil
    ) async throws -> SchedulingPoll {
        let starts = poll.startDates.sorted()
        var remoteLink = existingLink
        var hostToken: String?

        if remoteLink == nil {
            if let published = try? await PollWebClient.createPoll(
                   title: draft.title,
                   location: draft.location?.title,
                   duration: poll.duration,
                   startDates: starts
               ) {
                remoteLink = published.link
                hostToken = published.hostToken
            } else {
                let generatedId = String(UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(12))
                remoteLink = PollLink(id: generatedId, key: PollCrypto.generateKey())
            }
        }

        let pollURL = remoteLink.map(PollDeepLink.url(for:))
        var holds: [PollHold] = []
        for start in starts {
            var holdDraft = draft
            holdDraft.isAllDay = false
            holdDraft.recurrence = nil
            holdDraft.alerts = []
            holdDraft.startDate = start
            holdDraft.endDate = start.addingTimeInterval(poll.duration)
            holdDraft.title = holdTitle(draft.title)
            if holdDraft.url == nil, let pollURL {
                holdDraft.url = pollURL
            }
            let reference = try await store.createEvent(holdDraft)
            holds.append(PollHold(id: UUID(), startDate: start, reference: reference))
        }
        let created = SchedulingPoll(
            id: UUID(),
            title: draft.title,
            duration: poll.duration,
            holds: holds,
            remoteLink: remoteLink,
            hostToken: hostToken
        )
        SchedulingPollStore.shared.save(created)
        return created
    }

    static func confirm(
        _ hold: PollHold,
        in poll: SchedulingPoll,
        store: CalendarStore
    ) async throws -> SchedulingPoll {
        if let event = await store.event(matching: hold.reference, near: hold.startDate) {
            var draft = try await store.eventDraft(for: event)
            draft.title = poll.title
            draft.alerts = [.defaultAlert(isAllDay: false)]
            if let existingURL = draft.url, PollDeepLink.parse(existingURL) != nil {
                draft.url = nil
            }
            try await store.updateEvent(event, with: draft)
        }
        for other in poll.holds where other.id != hold.id {
            if let event = await store.event(matching: other.reference, near: other.startDate) {
                try await store.deleteEvent(event)
            }
        }
        var confirmed = poll
        confirmed.confirmedHoldID = hold.id
        SchedulingPollStore.shared.save(confirmed)
        if let link = poll.remoteLink, let hostToken = poll.hostToken {
            try? await PollWebClient.confirmPoll(
                link: link,
                hostToken: hostToken,
                confirmedStartDate: hold.startDate
            )
        }
        return confirmed
    }

    static func deletePoll(
        _ poll: SchedulingPoll,
        deleting triggerEvent: CalendarEvent? = nil,
        store: CalendarStore
    ) async throws {
        var deletedTriggerEvent = false
        for hold in poll.holds {
            if let holdEvent = await store.event(matching: hold.reference, near: hold.startDate) {
                try await store.deleteEvent(holdEvent)
                if holdEvent.reference.localIdentifier == triggerEvent?.reference.localIdentifier {
                    deletedTriggerEvent = true
                }
            }
        }
        if let triggerEvent, !deletedTriggerEvent {
            try await store.deleteEvent(triggerEvent)
        }
        SchedulingPollStore.shared.remove(poll)
        if let link = poll.remoteLink, let hostToken = poll.hostToken {
            try? await PollWebClient.deletePoll(link: link, hostToken: hostToken)
        }
    }

    private static func holdTitle(_ title: String) -> String {
        String(
            localized: "Hold.TitleFormat",
            defaultValue: "[Hold] \(title)",
            table: "SchedulingPoll"
        )
    }
}
