import Foundation
import Planner

enum PollRemoteSyncResult {
    case unchanged
    case updated(SchedulingPoll)
}

@MainActor
enum PollHoldWriter {
    static func createHolds(
        for draft: EventDraft,
        poll: PollDraft,
        in store: CalendarStore,
        existingLink: PollLink? = nil
    ) async throws -> SchedulingPoll {
        let starts = poll.distinctStartDates
        var remoteLink = existingLink
        var hostToken: String?

        if remoteLink == nil {
            if let published = try? await PollWebClient.createPoll(
                   title: draft.title,
                   location: draft.location?.title,
                   duration: poll.duration,
                   startDates: starts,
                   expiryDaysAfterLast: poll.expiryDays
               ) {
                remoteLink = published.link
                hostToken = published.hostToken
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
        let confirmed = try await finalize(hold, in: poll, store: store)
        if let link = poll.remoteLink, let hostToken = SchedulingPollStore.shared.hostToken(for: poll) {
            try? await PollWebClient.confirmPoll(
                link: link,
                hostToken: hostToken,
                confirmedStartDate: hold.startDate
            )
        }
        return confirmed
    }

    private static func finalize(
        _ hold: PollHold,
        in poll: SchedulingPoll,
        store: CalendarStore
    ) async throws -> SchedulingPoll {
        var finalHold = hold
        if let event = await store.event(matching: hold.reference, near: hold.startDate) {
            let draft = confirmedDraft(from: try await store.eventDraft(for: event), title: poll.title)
            try await store.updateEvent(event, with: draft)
        } else {
            let reference = try await confirmedEventReference(for: hold, in: poll, store: store)
            finalHold = PollHold(id: hold.id, startDate: hold.startDate, reference: reference)
        }
        for other in poll.holds where other.id != hold.id {
            if let event = await store.event(matching: other.reference, near: other.startDate) {
                try await store.deleteEvent(event)
            }
        }
        var confirmed = poll
        confirmed.holds = poll.holds.map { $0.id == hold.id ? finalHold : $0 }
        confirmed.confirmedHoldID = hold.id
        SchedulingPollStore.shared.save(confirmed)
        return confirmed
    }

    private static func confirmedEventReference(
        for hold: PollHold,
        in poll: SchedulingPoll,
        store: CalendarStore
    ) async throws -> CalendarItemReference {
        let endDate = hold.startDate.addingTimeInterval(poll.duration)
        let sameTimeEvents = await store.backgroundEvents(in: DateInterval(start: hold.startDate, end: endDate))
        if let existing = sameTimeEvents.first(where: {
            $0.title == poll.title && abs($0.startDate.timeIntervalSince(hold.startDate)) < 60
        }) {
            return existing.reference
        }
        var draft = EventDraft(
            calendarIdentifier: store.defaultEventCalendarIdentifier ?? "",
            startDate: hold.startDate,
            endDate: endDate
        )
        for other in poll.holds where other.id != hold.id {
            if let event = await store.event(matching: other.reference, near: other.startDate) {
                draft = try await store.eventDraft(for: event)
                break
            }
        }
        draft.startDate = hold.startDate
        draft.endDate = endDate
        return try await store.createEvent(confirmedDraft(from: draft, title: poll.title))
    }

    private static func confirmedDraft(from original: EventDraft, title: String) -> EventDraft {
        var draft = original
        draft.title = title
        draft.alerts = [.defaultAlert(isAllDay: false)]
        if let existingURL = draft.url, PollDeepLink.parse(existingURL) != nil {
            draft.url = nil
        }
        return draft
    }

    static func deleteEvent(
        _ event: CalendarEvent,
        span: EventEditSpan,
        store: CalendarStore,
        undoCoordinator: UndoCoordinator
    ) async throws {
        if let poll = SchedulingPollStore.shared.activePoll(for: event) {
            await undoCoordinator.commitPending()
            try await deletePoll(poll, deleting: event, store: store)
        } else if let link = event.url.flatMap(PollDeepLink.parse),
                  let hostToken = PollHostTokenStore.token(forPollID: link.id) {
            await undoCoordinator.commitPending()
            try await deleteSyncedHoldEvent(event, link: link, hostToken: hostToken, store: store)
        } else {
            try await undoCoordinator.deleteEvent(event, span: span)
        }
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
        let hostToken = SchedulingPollStore.shared.hostToken(for: poll)
        SchedulingPollStore.shared.remove(poll)
        if let link = poll.remoteLink, let hostToken {
            try? await PollWebClient.deletePoll(link: link, hostToken: hostToken)
        }
    }

    private static func deleteSyncedHoldEvent(
        _ event: CalendarEvent,
        link: PollLink,
        hostToken: String,
        store: CalendarStore
    ) async throws {
        if let remote = try? await PollWebClient.fetchPoll(link: link) {
            let reconstructed = await SchedulingPollStore.shared.reconstructPoll(
                from: remote,
                hostToken: hostToken,
                store: store
            )
            try await deletePoll(reconstructed, deleting: event, store: store)
            return
        }
        try await store.deleteEvent(event)
        PollHostTokenStore.delete(forPollID: link.id)
        try? await PollWebClient.deletePoll(link: link, hostToken: hostToken)
    }

    static func submitManualResponse(
        _ respondent: PollRespondent,
        to poll: SchedulingPoll
    ) async throws -> SchedulingPoll {
        var updated = poll
        if let link = poll.remoteLink {
            let remote = try await PollWebClient.fetchPoll(link: link)
            var wireAnswers: [String: PollAnswer] = [:]
            for (holdID, answer) in respondent.answers {
                guard let hold = poll.holds.first(where: { $0.id == holdID }),
                      let option = remote.payload.options.first(where: {
                          abs($0.startDate.timeIntervalSince(hold.startDate)) < 60
                      }) else { continue }
                wireAnswers[option.id] = answer
            }
            try await PollWebClient.submitResponse(
                link: link,
                name: respondent.name,
                answers: wireAnswers,
                voterToken: PollCrypto.generateToken()
            )
            let refreshed = try await PollWebClient.fetchPoll(link: link)
            updated.respondents = SchedulingPollStore.shared.mapResponses(from: refreshed, holds: updated.holds)
        } else {
            updated.respondents.append(respondent)
        }
        SchedulingPollStore.shared.save(updated)
        return updated
    }

    static func syncRemoteState(
        for poll: SchedulingPoll,
        store: CalendarStore
    ) async -> PollRemoteSyncResult {
        guard let link = poll.remoteLink else { return .unchanged }
        do {
            let remote = try await PollWebClient.fetchPoll(link: link)
            var updated = poll
            updated.respondents = SchedulingPollStore.shared.mapResponses(from: remote, holds: updated.holds)
            if updated.confirmedHoldID == nil,
               let confirmedHold = SchedulingPollStore.shared.confirmedHold(from: remote, holds: updated.holds) {
                if let applied = try? await finalize(confirmedHold, in: updated, store: store) {
                    return .updated(applied)
                }
            }
            SchedulingPollStore.shared.save(updated)
            return .updated(updated)
        } catch {
            return .unchanged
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
