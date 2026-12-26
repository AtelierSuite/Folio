import Foundation
@testable import Planner
import Testing

@MainActor
struct PollRemoteSyncTests {
    private static let firstStart = Date(timeIntervalSince1970: 1_800_000_000)
    private static let secondStart = Date(timeIntervalSince1970: 1_800_086_400)
    private static let duration: TimeInterval = 3_600

    @Test
    func applyingRemoteConfirmationAfterHostDeletedEventDoesNotRecreateIt() async throws {
        let (source, store) = await makeStore()
        let link = PollLink(id: "RemoteSyncDeleted", key: PollCrypto.generateKey())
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
        let savedPoll = makeSavedOpenPoll(
            link: link,
            firstReference: firstReference,
            secondReference: secondReference
        )

        for event in source.currentEvents {
            try await store.deleteEvent(event)
        }

        let remote = makeConfirmedRemotePoll(link: link, confirmedOptionID: "o2")
        let updated = await PollCalendarCoordinator.applyRemoteState(remote, to: savedPoll, store: store)

        let confirmedHold = try #require(updated.holds.first { $0.id == updated.confirmedHoldID })
        #expect(confirmedHold.startDate == Self.secondStart)
        #expect(source.currentEvents.isEmpty)
    }

    @Test
    func applyingRemoteConfirmationWithNotYetSyncedHoldsDoesNotCreateDuplicate() async throws {
        let (source, store) = await makeStore()
        let link = PollLink(id: "RemoteSyncUnsynced", key: PollCrypto.generateKey())
        let savedPoll = makeSavedOpenPoll(link: link)
        let finishedReference = try await store.createEvent(EventDraft(
            title: "Design Review",
            calendarIdentifier: "personal",
            startDate: Self.secondStart,
            endDate: Self.secondStart.addingTimeInterval(Self.duration),
            alerts: [.defaultAlert(isAllDay: false)]
        ))

        let remote = makeConfirmedRemotePoll(link: link, confirmedOptionID: "o2")
        let updated = await PollCalendarCoordinator.applyRemoteState(remote, to: savedPoll, store: store)

        let confirmedHold = try #require(updated.holds.first { $0.id == updated.confirmedHoldID })
        #expect(confirmedHold.startDate == Self.secondStart)
        #expect(source.currentEvents.count == 1)
        #expect(source.currentEvents.first?.reference.localIdentifier == finishedReference.localIdentifier)
    }

    @Test
    func applyingRemoteConfirmationWithOldLinkedHoldNextToFinishedEventDeletesHold() async throws {
        let (source, store) = await makeStore()
        let link = PollLink(id: "RemoteSyncLeftover", key: PollCrypto.generateKey())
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

        let savedPoll = makeSavedOpenPoll(link: link, firstReference: obsoleteReference)
        let remote = makeConfirmedRemotePoll(link: link, confirmedOptionID: "o2")
        let updated = await PollCalendarCoordinator.applyRemoteState(remote, to: savedPoll, store: store)

        let confirmedHold = try #require(updated.holds.first { $0.id == updated.confirmedHoldID })
        #expect(confirmedHold.startDate == Self.secondStart)
        #expect(source.currentEvents.count == 1)
        #expect(source.currentEvents.first?.reference.localIdentifier == finishedReference.localIdentifier)
        #expect(!source.currentEvents.contains { $0.reference.localIdentifier == obsoleteReference.localIdentifier })
    }

    @Test
    func applyingRemoteConfirmationUpdatesChosenHoldAndDeletesObsoleteHolds() async throws {
        let (source, store) = await makeStore()
        let link = PollLink(id: "RemoteSyncNormal", key: PollCrypto.generateKey())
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

        let savedPoll = makeSavedOpenPoll(
            link: link,
            firstReference: firstReference,
            secondReference: secondReference
        )
        let remote = makeConfirmedRemotePoll(link: link, confirmedOptionID: "o2")
        let updated = await PollCalendarCoordinator.applyRemoteState(remote, to: savedPoll, store: store)

        let confirmedHold = try #require(updated.holds.first { $0.id == updated.confirmedHoldID })
        #expect(confirmedHold.reference.localIdentifier == secondReference.localIdentifier)
        #expect(source.currentEvents.count == 1)
        let finalEvent = try #require(source.currentEvents.first)
        #expect(finalEvent.reference.localIdentifier == secondReference.localIdentifier)
        #expect(finalEvent.title == "Design Review")
        #expect(finalEvent.url == nil)
    }
}

private extension PollRemoteSyncTests {
    func makeStore() async -> (FakeCalendarDataSource, CalendarStore) {
        let source = FakeCalendarDataSource(
            events: [],
            calendars: [Fixtures.plannerCalendar("personal"), Fixtures.plannerCalendar("work")]
        )
        source.setDefaultEventCalendarIdentifier("personal")
        let store = await CalendarStore(source: source).loaded()
        return (source, store)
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

    func makeSavedOpenPoll(
        link: PollLink,
        firstReference: CalendarItemReference? = nil,
        secondReference: CalendarItemReference? = nil
    ) -> SchedulingPoll {
        let first = firstReference ?? CalendarItemReference(
            externalIdentifier: nil,
            localIdentifier: "remote-\(link.id)-o1",
            calendarIdentifier: "",
            title: "Design Review",
            startDate: Self.firstStart
        )
        let second = secondReference ?? CalendarItemReference(
            externalIdentifier: nil,
            localIdentifier: "remote-\(link.id)-o2",
            calendarIdentifier: "",
            title: "Design Review",
            startDate: Self.secondStart
        )
        return SchedulingPoll(
            id: UUID(),
            title: "Design Review",
            duration: Self.duration,
            holds: [
                PollHold(id: UUID(), startDate: Self.firstStart, reference: first),
                PollHold(id: UUID(), startDate: Self.secondStart, reference: second)
            ],
            remoteLink: link,
            hostToken: "host-token"
        )
    }
}
