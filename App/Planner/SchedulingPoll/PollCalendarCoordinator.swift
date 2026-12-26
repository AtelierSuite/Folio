import Foundation

@MainActor
public enum PollCalendarCoordinator {
    public static func finalize(
        _ hold: PollHold,
        in poll: SchedulingPoll,
        store: CalendarStore,
        onConfirmedEventSaved: ((SchedulingPoll) -> Void)? = nil
    ) async throws -> SchedulingPoll {
        let confirmedReference: CalendarItemReference
        if let existingHoldEvent = await holdEvent(for: hold, link: poll.remoteLink, in: store) {
            let originalDraft = try await store.eventDraft(for: existingHoldEvent)
            let draft = confirmedDraft(from: originalDraft, title: poll.title)
            confirmedReference = try await store.updateEvent(existingHoldEvent, with: draft)
        } else {
            confirmedReference = try await createConfirmedEvent(for: hold, in: poll, store: store)
        }

        let finalHold = PollHold(id: hold.id, startDate: hold.startDate, reference: confirmedReference)
        var updated = poll
        updated.holds = poll.holds.map { $0.id == hold.id ? finalHold : $0 }

        do {
            for other in poll.holds where other.id != hold.id {
                if let event = await holdEvent(for: other, link: poll.remoteLink, in: store),
                   event.reference.localIdentifier != confirmedReference.localIdentifier {
                    try await store.deleteEvent(event)
                }
            }
        } catch {
            onConfirmedEventSaved?(updated)
            throw error
        }

        updated.confirmedHoldID = hold.id
        return updated
    }

    public static func reconstructPoll(
        from remote: DecryptedRemotePoll,
        hostToken: String,
        store: CalendarStore,
        existing: SchedulingPoll? = nil,
        finalizeIfConfirmed: Bool = true
    ) async -> SchedulingPoll {
        var poll: SchedulingPoll
        let hasLinkedHoldEvents: Bool
        if var existing {
            if existing.hostToken == nil {
                existing.hostToken = hostToken
            }
            existing.respondents = mapResponses(from: remote, holds: existing.holds)
            poll = existing
            hasLinkedHoldEvents = true
        } else {
            let built = await buildReconstructedPoll(from: remote, hostToken: hostToken, store: store)
            poll = built.poll
            hasLinkedHoldEvents = built.hasLinkedHoldEvents
        }
        if finalizeIfConfirmed,
           poll.confirmedHoldID == nil,
           let confirmed = confirmedHold(from: remote, holds: poll.holds) {
            if !hasLinkedHoldEvents {
                poll.confirmedHoldID = confirmed.id
                return poll
            }
            if let finalized = try? await finalize(
                confirmed,
                in: poll,
                store: store,
                onConfirmedEventSaved: { poll = $0 }
            ) {
                return finalized
            }
        }
        return poll
    }

    private static func buildReconstructedPoll(
        from remote: DecryptedRemotePoll,
        hostToken: String,
        store: CalendarStore
    ) async -> (poll: SchedulingPoll, hasLinkedHoldEvents: Bool) {
        let dates = remote.payload.options.map(\.startDate).sorted()
        var matchingEvents: [CalendarEvent] = []
        if let earliest = dates.first, let latest = dates.last {
            let start = earliest.addingTimeInterval(-86_400)
            let end = latest.addingTimeInterval(remote.payload.duration + 86_400)
            let fetchedEvents = await store.delayedEvents(in: DateInterval(start: start, end: end))
            matchingEvents = fetchedEvents.filter { event in
                event.url.flatMap(PollDeepLink.parse)?.id == remote.link.id
            }
        }

        let holds: [PollHold] = remote.payload.options.map { option in
            let matchedEvent = matchingEvents.first {
                abs($0.scheduledStartDate.timeIntervalSince(option.startDate)) < 60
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

        let poll = SchedulingPoll(
            id: UUID(),
            title: remote.payload.title,
            duration: remote.payload.duration,
            holds: holds,
            respondents: mapResponses(from: remote, holds: holds),
            confirmedHoldID: nil,
            remoteLink: remote.link,
            hostToken: hostToken
        )
        return (poll, !matchingEvents.isEmpty)
    }

    public static func mapResponses(
        from remote: DecryptedRemotePoll,
        holds: [PollHold]
    ) -> [PollRespondent] {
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

    public static func confirmedHold(
        from remote: DecryptedRemotePoll,
        holds: [PollHold]
    ) -> PollHold? {
        guard let confirmedOptionID = remote.payload.confirmedOptionId,
              let option = remote.payload.options.first(where: { $0.id == confirmedOptionID }) else {
            return nil
        }
        return holds.first { abs($0.startDate.timeIntervalSince(option.startDate)) < 60 }
    }

    static func holdEvent(
        for hold: PollHold,
        link: PollLink?,
        in store: CalendarStore
    ) async -> CalendarEvent? {
        if let matched = await store.event(matching: hold.reference, near: hold.startDate) {
            return matched
        }
        guard let link else { return nil }
        let window = DateInterval(
            start: hold.startDate.addingTimeInterval(-86_400),
            end: hold.startDate.addingTimeInterval(86_400)
        )
        let candidates = await store.delayedEvents(in: window)
        return candidates.first { event in
            event.url.flatMap(PollDeepLink.parse)?.id == link.id
                && abs(event.scheduledStartDate.timeIntervalSince(hold.startDate)) < 60
        }
    }

    private static func createConfirmedEvent(
        for hold: PollHold,
        in poll: SchedulingPoll,
        store: CalendarStore
    ) async throws -> CalendarItemReference {
        await store.loadCalendarsIfNeeded()
        let endDate = hold.startDate.addingTimeInterval(poll.duration)
        let fallbackCalendar = writableCalendarIdentifier(
            preferring: hold.reference.calendarIdentifier,
            in: store
        )
        var draft = EventDraft(
            calendarIdentifier: fallbackCalendar,
            startDate: hold.startDate,
            endDate: endDate
        )
        for other in poll.holds where other.id != hold.id {
            if let event = await holdEvent(for: other, link: poll.remoteLink, in: store),
               let otherDraft = try? await store.eventDraft(for: event) {
                draft = otherDraft
                if !store.writableEventCalendars.contains(where: { $0.id == draft.calendarIdentifier }) {
                    draft.calendarIdentifier = fallbackCalendar
                }
                break
            }
        }
        draft.startDate = hold.startDate
        draft.endDate = endDate
        return try await store.createEvent(confirmedDraft(from: draft, title: poll.title))
    }

    private static func writableCalendarIdentifier(
        preferring calendarIdentifier: String,
        in store: CalendarStore
    ) -> String {
        if !calendarIdentifier.isEmpty,
           store.writableEventCalendars.contains(where: { $0.id == calendarIdentifier }) {
            return calendarIdentifier
        }
        return store.defaultEventCalendarIdentifier ?? ""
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
}
