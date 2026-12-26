import Foundation
@testable import Planner
import Testing

@MainActor
struct PollCalendarCoordinatorTests {
    private static let firstStart = Date(timeIntervalSince1970: 1_800_000_000)
    private static let secondStart = Date(timeIntervalSince1970: 1_800_086_400)
    private static let duration: TimeInterval = 3_600

    @Test
    func missingHoldDoesNotReuseUnrelatedEventInAnotherCalendar() async throws {
        let (source, store) = await makeStore()
        let link = PollLink(id: "PollIdentity1", key: PollCrypto.generateKey())
        let unrelatedReference = try await store.createEvent(EventDraft(
            title: "Team Dinner",
            calendarIdentifier: "work",
            startDate: Self.firstStart,
            endDate: Self.firstStart.addingTimeInterval(Self.duration),
            notes: "Different event"
        ))
        let survivingReference = try await store.createEvent(EventDraft(
            title: "[Hold] Team Dinner",
            calendarIdentifier: "personal",
            startDate: Self.secondStart,
            endDate: Self.secondStart.addingTimeInterval(Self.duration),
            location: EventLocation(title: "Shibuya"),
            url: PollDeepLink.url(for: link),
            notes: "Poll notes"
        ))
        let missingHold = makeMissingHold(startDate: Self.firstStart, calendarIdentifier: "personal")
        let survivingHold = PollHold(id: UUID(), startDate: Self.secondStart, reference: survivingReference)
        let poll = SchedulingPoll(
            id: UUID(),
            title: "Team Dinner",
            duration: Self.duration,
            holds: [missingHold, survivingHold],
            remoteLink: link
        )

        let confirmed = try await PollCalendarCoordinator.finalize(missingHold, in: poll, store: store)

        #expect(confirmed.confirmedHoldID == missingHold.id)
        let confirmedHold = try #require(confirmed.holds.first { $0.id == missingHold.id })
        let confirmedIdentifier = confirmedHold.reference.localIdentifier
        #expect(confirmedIdentifier != unrelatedReference.localIdentifier)

        let events = source.currentEvents
        #expect(events.count == 2)
        let unrelated = try #require(
            events.first { $0.reference.localIdentifier == unrelatedReference.localIdentifier }
        )
        #expect(unrelated.calendarIdentifier == "work")
        #expect(unrelated.notes == "Different event")

        let created = try #require(events.first { $0.reference.localIdentifier == confirmedIdentifier })
        #expect(created.calendarIdentifier == "personal")
        #expect(created.title == "Team Dinner")
        #expect(created.location == "Shibuya")
        #expect(created.notes == "Poll notes")
        #expect(created.url == nil)
        #expect(!events.contains { $0.reference.localIdentifier == survivingReference.localIdentifier })
    }

    @Test
    func missingHoldDoesNotReuseUnrelatedEventInSameCalendar() async throws {
        let (source, store) = await makeStore()
        let unrelatedReference = try await store.createEvent(EventDraft(
            title: "Team Dinner",
            calendarIdentifier: "personal",
            startDate: Self.firstStart,
            endDate: Self.firstStart.addingTimeInterval(Self.duration)
        ))
        let secondHoldReference = try await store.createEvent(EventDraft(
            title: "[Hold] Team Dinner",
            calendarIdentifier: "personal",
            startDate: Self.secondStart,
            endDate: Self.secondStart.addingTimeInterval(Self.duration)
        ))
        let missingHold = makeMissingHold(startDate: Self.firstStart, calendarIdentifier: "personal")
        let secondHold = PollHold(id: UUID(), startDate: Self.secondStart, reference: secondHoldReference)
        let poll = SchedulingPoll(
            id: UUID(),
            title: "Team Dinner",
            duration: Self.duration,
            holds: [missingHold, secondHold]
        )

        let confirmed = try await PollCalendarCoordinator.finalize(missingHold, in: poll, store: store)

        let confirmedHold = try #require(confirmed.holds.first { $0.id == missingHold.id })
        #expect(confirmedHold.reference.localIdentifier != unrelatedReference.localIdentifier)
        #expect(source.currentEvents.count == 2)
        #expect(source.currentEvents.contains { $0.reference.localIdentifier == unrelatedReference.localIdentifier })
        #expect(!source.currentEvents.contains { $0.reference.localIdentifier == secondHoldReference.localIdentifier })
    }

    @Test
    func failedConfirmationCreationKeepsOtherHoldsIntact() async throws {
        let (source, store) = await makeStore(
            calendars: [makeReadOnlyCalendar("readonly")],
            defaultCalendarID: nil
        )
        let survivingEvent = makeReadOnlyHoldEvent(localIdentifier: "loc-hold-2", startDate: Self.secondStart)
        source.seed([survivingEvent])

        let missingHold = makeSyntheticHold(startDate: Self.firstStart, localIdentifier: "remote-missing")
        let survivingHold = PollHold(id: UUID(), startDate: Self.secondStart, reference: survivingEvent.reference)
        let poll = SchedulingPoll(
            id: UUID(),
            title: "Team Dinner",
            duration: Self.duration,
            holds: [missingHold, survivingHold]
        )

        await #expect(throws: EventEditingError.noWritableCalendar) {
            _ = try await PollCalendarCoordinator.finalize(missingHold, in: poll, store: store)
        }

        let identifiers = source.currentEvents.map(\.reference.localIdentifier)
        #expect(identifiers == ["loc-hold-2"])
    }

    @Test
    func reusesHoldMatchedByPollURLWhenReferenceIsSynthetic() async throws {
        let (source, store) = await makeStore()
        let link = PollLink(id: "PollURLMatch1", key: PollCrypto.generateKey())
        let pollURL = PollDeepLink.url(for: link)

        let firstReference = try await store.createEvent(EventDraft(
            title: "[Hold] Team Dinner",
            calendarIdentifier: "personal",
            startDate: Self.firstStart,
            endDate: Self.firstStart.addingTimeInterval(Self.duration),
            url: pollURL
        ))
        let secondReference = try await store.createEvent(EventDraft(
            title: "[Hold] Team Dinner",
            calendarIdentifier: "personal",
            startDate: Self.secondStart,
            endDate: Self.secondStart.addingTimeInterval(Self.duration),
            url: pollURL
        ))
        let syntheticFirstHold = makeSyntheticHold(startDate: Self.firstStart, localIdentifier: "remote-\(link.id)-o1")
        let secondHold = PollHold(id: UUID(), startDate: Self.secondStart, reference: secondReference)
        let poll = SchedulingPoll(
            id: UUID(),
            title: "Team Dinner",
            duration: Self.duration,
            holds: [syntheticFirstHold, secondHold],
            remoteLink: link
        )

        let confirmed = try await PollCalendarCoordinator.finalize(syntheticFirstHold, in: poll, store: store)

        #expect(confirmed.confirmedHoldID == syntheticFirstHold.id)
        let confirmedHold = try #require(confirmed.holds.first { $0.id == syntheticFirstHold.id })
        #expect(confirmedHold.reference.localIdentifier == firstReference.localIdentifier)
        #expect(source.currentEvents.count == 1)
        let updatedEvent = try #require(source.currentEvents.first)
        #expect(updatedEvent.title == "Team Dinner")
        #expect(updatedEvent.url == nil)
    }

    @Test
    func deleteFailureReportsConfirmedEventWithoutMarkingConfirmed() async throws {
        let (source, store) = await makeStore(
            calendars: [Fixtures.plannerCalendar("personal"), makeReadOnlyCalendar("readonly")],
            defaultCalendarID: "personal"
        )
        let lockedOtherHold = makeReadOnlyHoldEvent(localIdentifier: "loc-locked", startDate: Self.secondStart)
        source.seed([lockedOtherHold])

        let missingHold = makeSyntheticHold(startDate: Self.firstStart, localIdentifier: "remote-missing")
        let lockedHold = PollHold(id: UUID(), startDate: Self.secondStart, reference: lockedOtherHold.reference)
        let poll = SchedulingPoll(
            id: UUID(),
            title: "Team Dinner",
            duration: Self.duration,
            holds: [missingHold, lockedHold]
        )

        var partialUpdate: SchedulingPoll?
        await #expect(throws: EventEditingError.readOnly) {
            _ = try await PollCalendarCoordinator.finalize(
                missingHold,
                in: poll,
                store: store,
                onConfirmedEventSaved: { partialUpdate = $0 }
            )
        }

        let partial = try #require(partialUpdate)
        #expect(partial.confirmedHoldID == nil)
        let updatedHold = try #require(partial.holds.first { $0.id == missingHold.id })
        #expect(updatedHold.reference.localIdentifier != "remote-missing")
        #expect(source.currentEvents.contains { $0.reference.localIdentifier == updatedHold.reference.localIdentifier })
    }
}

private extension PollCalendarCoordinatorTests {
    func makeStore(
        calendars: [PlannerCalendar] = [
            Fixtures.plannerCalendar("personal"),
            Fixtures.plannerCalendar("work")
        ],
        defaultCalendarID: String? = "personal"
    ) async -> (FakeCalendarDataSource, CalendarStore) {
        let source = FakeCalendarDataSource(events: [], calendars: calendars)
        source.setDefaultEventCalendarIdentifier(defaultCalendarID)
        let store = await CalendarStore(source: source).loaded()
        return (source, store)
    }

    func makeReadOnlyCalendar(_ identifier: String) -> PlannerCalendar {
        PlannerCalendar(
            id: identifier,
            title: identifier,
            kind: .event,
            color: .gray,
            sourceIdentifier: "source",
            sourceTitle: "Subscribed",
            sourceType: .local,
            isReadOnly: true
        )
    }

    func makeReadOnlyHoldEvent(localIdentifier: String, startDate: Date) -> CalendarEvent {
        CalendarEvent(
            reference: CalendarItemReference(
                externalIdentifier: "ext-\(localIdentifier)",
                localIdentifier: localIdentifier,
                calendarIdentifier: "readonly",
                title: "[Hold] Team Dinner",
                startDate: startDate
            ),
            calendarIdentifier: "readonly",
            title: "[Hold] Team Dinner",
            startDate: startDate,
            endDate: startDate.addingTimeInterval(Self.duration),
            isReadOnly: true
        )
    }

    func makeMissingHold(startDate: Date, calendarIdentifier: String) -> PollHold {
        PollHold(
            id: UUID(),
            startDate: startDate,
            reference: CalendarItemReference(
                externalIdentifier: "deleted-ext",
                localIdentifier: "deleted-loc",
                calendarIdentifier: calendarIdentifier,
                title: "[Hold] Team Dinner",
                startDate: startDate
            )
        )
    }

    func makeSyntheticHold(startDate: Date, localIdentifier: String) -> PollHold {
        PollHold(
            id: UUID(),
            startDate: startDate,
            reference: CalendarItemReference(
                externalIdentifier: nil,
                localIdentifier: localIdentifier,
                calendarIdentifier: "",
                title: "Team Dinner",
                startDate: startDate
            )
        )
    }
}
