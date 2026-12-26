import Foundation
@testable import Planner
import Testing

@MainActor
struct PollReconstructionTests {
    private static let firstStart = Date(timeIntervalSince1970: 1_800_000_000)
    private static let secondStart = Date(timeIntervalSince1970: 1_800_086_400)
    private static let duration: TimeInterval = 3_600

    @Test
    func reconstructingConfirmedPollFinalizesSurvivingHoldAndDeletesObsoleteHolds() async throws {
        let (source, store) = await makeStore()
        let link = PollLink(id: "Reconstruct1", key: PollCrypto.generateKey())
        let pollURL = PollDeepLink.url(for: link)

        let firstReference = try await store.createEvent(EventDraft(
            title: "[Hold] Design Review",
            calendarIdentifier: "personal",
            startDate: Self.firstStart,
            endDate: Self.firstStart.addingTimeInterval(Self.duration),
            url: pollURL
        ))
        let secondReference = try await store.createEvent(EventDraft(
            title: "[Hold] Design Review",
            calendarIdentifier: "personal",
            startDate: Self.secondStart,
            endDate: Self.secondStart.addingTimeInterval(Self.duration),
            url: pollURL
        ))

        let remote = makeConfirmedRemotePoll(link: link, confirmedOptionID: "o2")
        let reconstructed = await PollCalendarCoordinator.reconstructPoll(
            from: remote,
            hostToken: "host-token",
            store: store
        )

        let confirmedHold = try #require(reconstructed.holds.first { $0.id == reconstructed.confirmedHoldID })
        #expect(confirmedHold.reference.localIdentifier == secondReference.localIdentifier)
        #expect(source.currentEvents.count == 1)
        let finalEvent = try #require(source.currentEvents.first)
        #expect(finalEvent.reference.localIdentifier == secondReference.localIdentifier)
        #expect(finalEvent.title == "Design Review")
        #expect(finalEvent.url == nil)
        #expect(!source.currentEvents.contains { $0.reference.localIdentifier == firstReference.localIdentifier })
    }

    @Test
    func reconstructingConfirmedPollWithMissingHoldDeletesObsoleteHoldsWithoutCreatingEvent() async throws {
        let (source, store) = await makeStore()
        let link = PollLink(id: "Reconstruct2", key: PollCrypto.generateKey())
        let pollURL = PollDeepLink.url(for: link)

        _ = try await store.createEvent(EventDraft(
            title: "[Hold] Design Review",
            calendarIdentifier: "work",
            startDate: Self.firstStart,
            endDate: Self.firstStart.addingTimeInterval(Self.duration),
            location: EventLocation(title: "Studio"),
            url: pollURL
        ))

        let remote = makeConfirmedRemotePoll(link: link, confirmedOptionID: "o2")
        let reconstructed = await PollCalendarCoordinator.reconstructPoll(
            from: remote,
            hostToken: "host-token",
            store: store
        )

        let confirmedHold = try #require(reconstructed.holds.first { $0.id == reconstructed.confirmedHoldID })
        #expect(confirmedHold.startDate == Self.secondStart)
        #expect(source.currentEvents.isEmpty)
    }

    @Test
    func reconstructingConfirmedPollLeavesUnconfirmedWhenFinalizationFails() async {
        let (source, store) = await makeStore(
            calendars: [makeReadOnlyCalendar("readonly")],
            defaultCalendarID: nil
        )
        let link = PollLink(id: "Reconstruct3", key: PollCrypto.generateKey())
        let obsoleteHold = CalendarEvent(
            reference: CalendarItemReference(
                externalIdentifier: "ext-obsolete",
                localIdentifier: "loc-obsolete",
                calendarIdentifier: "readonly",
                title: "[Hold] Design Review",
                startDate: Self.firstStart
            ),
            calendarIdentifier: "readonly",
            title: "[Hold] Design Review",
            url: PollDeepLink.url(for: link),
            startDate: Self.firstStart,
            endDate: Self.firstStart.addingTimeInterval(Self.duration),
            isReadOnly: true
        )
        source.seed([obsoleteHold])

        let remote = makeConfirmedRemotePoll(link: link, confirmedOptionID: "o2")
        let reconstructed = await PollCalendarCoordinator.reconstructPoll(
            from: remote,
            hostToken: "host-token",
            store: store
        )

        #expect(reconstructed.confirmedHoldID == nil)
        #expect(source.currentEvents.map(\.reference.localIdentifier) == ["loc-obsolete"])
    }

    @Test
    func reconstructingWithoutFinalizationKeepsHoldsAndUnconfirmedState() async throws {
        let (source, store) = await makeStore()
        let link = PollLink(id: "Reconstruct4", key: PollCrypto.generateKey())
        let pollURL = PollDeepLink.url(for: link)

        _ = try await store.createEvent(EventDraft(
            title: "[Hold] Design Review",
            calendarIdentifier: "personal",
            startDate: Self.firstStart,
            endDate: Self.firstStart.addingTimeInterval(Self.duration),
            url: pollURL
        ))

        let remote = makeConfirmedRemotePoll(link: link, confirmedOptionID: "o2")
        let reconstructed = await PollCalendarCoordinator.reconstructPoll(
            from: remote,
            hostToken: "host-token",
            store: store,
            finalizeIfConfirmed: false
        )

        #expect(reconstructed.confirmedHoldID == nil)
        #expect(source.currentEvents.count == 1)
        #expect(source.currentEvents.first?.title == "[Hold] Design Review")
    }

    @Test
    func reconstructingConfirmedPollWithOnlyFinishedLinkFreeEventDoesNotCreateDuplicate() async throws {
        let (source, store) = await makeStore()
        let link = PollLink(id: "Reconstruct5", key: PollCrypto.generateKey())
        let finishedReference = try await store.createEvent(EventDraft(
            title: "Design Review",
            calendarIdentifier: "personal",
            startDate: Self.secondStart,
            endDate: Self.secondStart.addingTimeInterval(Self.duration),
            alerts: [.defaultAlert(isAllDay: false)]
        ))

        let remote = makeConfirmedRemotePoll(link: link, confirmedOptionID: "o2")
        let reconstructed = await PollCalendarCoordinator.reconstructPoll(
            from: remote,
            hostToken: "host-token",
            store: store
        )

        let confirmedHold = try #require(reconstructed.holds.first { $0.id == reconstructed.confirmedHoldID })
        #expect(confirmedHold.startDate == Self.secondStart)
        #expect(source.currentEvents.count == 1)
        #expect(source.currentEvents.first?.reference.localIdentifier == finishedReference.localIdentifier)
    }

    @Test
    func reconstructingConfirmedPollAfterHostDeletedConfirmedEventDoesNotRecreateIt() async throws {
        let (source, store) = await makeStore()
        let link = PollLink(id: "Reconstruct6", key: PollCrypto.generateKey())

        let remote = makeConfirmedRemotePoll(link: link, confirmedOptionID: "o2")
        let reconstructed = await PollCalendarCoordinator.reconstructPoll(
            from: remote,
            hostToken: "host-token",
            store: store
        )

        let confirmedHold = try #require(reconstructed.holds.first { $0.id == reconstructed.confirmedHoldID })
        #expect(confirmedHold.startDate == Self.secondStart)
        #expect(source.currentEvents.isEmpty)
    }

    @Test
    func reconstructingConfirmedPollWithOldLinkedHoldNextToFinishedEventDeletesHoldWithoutDuplicate() async throws {
        let (source, store) = await makeStore()
        let link = PollLink(id: "Reconstruct7", key: PollCrypto.generateKey())
        let pollURL = PollDeepLink.url(for: link)

        let obsoleteReference = try await store.createEvent(EventDraft(
            title: "[Hold] Design Review",
            calendarIdentifier: "personal",
            startDate: Self.firstStart,
            endDate: Self.firstStart.addingTimeInterval(Self.duration),
            url: pollURL
        ))
        let finishedReference = try await store.createEvent(EventDraft(
            title: "Design Review",
            calendarIdentifier: "personal",
            startDate: Self.secondStart,
            endDate: Self.secondStart.addingTimeInterval(Self.duration),
            alerts: [.defaultAlert(isAllDay: false)]
        ))

        let remote = makeConfirmedRemotePoll(link: link, confirmedOptionID: "o2")
        let reconstructed = await PollCalendarCoordinator.reconstructPoll(
            from: remote,
            hostToken: "host-token",
            store: store
        )

        let confirmedHold = try #require(reconstructed.holds.first { $0.id == reconstructed.confirmedHoldID })
        #expect(confirmedHold.startDate == Self.secondStart)
        #expect(source.currentEvents.count == 1)
        #expect(source.currentEvents.first?.reference.localIdentifier == finishedReference.localIdentifier)
        #expect(!source.currentEvents.contains { $0.reference.localIdentifier == obsoleteReference.localIdentifier })
    }
}

private extension PollReconstructionTests {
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

    func makeConfirmedRemotePoll(link: PollLink, confirmedOptionID: String) -> DecryptedRemotePoll {
        DecryptedRemotePoll(
            link: link,
            payload: RemotePollPayload(
                version: 1,
                title: "Design Review",
                location: nil,
                duration: Self.duration,
                options: [
                    RemotePollOption(id: "o1", start: Self.firstStart.timeIntervalSince1970),
                    RemotePollOption(id: "o2", start: Self.secondStart.timeIntervalSince1970)
                ],
                confirmedOptionId: confirmedOptionID
            ),
            responses: []
        )
    }
}
