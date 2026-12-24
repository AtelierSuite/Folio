import Foundation
import Testing
@testable import Planner

@MainActor
struct AgentToolboxEventTests {
    @Test func listsTheWeekAheadInShownCalendars() async throws {
        let fixture = try await AgentToolboxFixture(hiding: ["home"])
        fixture.seed([
            IntentTestSupport.event("Earlier today", start: Fixtures.date(2026, 10, 29, hour: 8)),
            IntentTestSupport.event("Hidden", start: Fixtures.date(2026, 10, 30), calendarIdentifier: "home"),
            IntentTestSupport.event("Next week", start: Fixtures.date(2026, 11, 4, hour: 9)),
            IntentTestSupport.event("Too far", start: Fixtures.date(2026, 11, 6, hour: 9))
        ])

        #expect(try await fixture.titles(.listEvents) == ["Earlier today", "Next week"])
    }

    @Test func aRangeOfDaysIncludesTheLastDay() async throws {
        let fixture = try await AgentToolboxFixture()
        fixture.seed([IntentTestSupport.event("Dinner", start: Fixtures.date(2026, 12, 2, hour: 19))])

        #expect(try await fixture.titles(.listEvents, ["start": "2026-12-01", "end": "2026-12-02"]) == ["Dinner"])
        #expect(try await fixture.titles(.listEvents, ["start": "2026-12-01", "end": "2026-12-01"]).isEmpty)
    }

    @Test func findsEventsFarFromTodayByTheirIdentifier() async throws {
        let fixture = try await AgentToolboxFixture()
        fixture.seed([IntentTestSupport.event("Wedding", start: Fixtures.date(2028, 5, 1, hour: 11), notes: "Suit")])
        let listed = try await fixture.call(.listEvents, ["start": "2028-05-01"])
        let identifier = try #require((listed["items"] as? [[String: Any]])?.first?["id"] as? String)

        let found = try await fixture.call(.getEvent, ["event_id": identifier])

        #expect(found["notes"] as? String == "Suit")
    }

    @Test func aStartWithoutATimeMakesAnAllDayEvent() async throws {
        let fixture = try await AgentToolboxFixture()

        let trip = try await fixture.call(
            .createEvent, ["title": "Trip", "start": "2026-11-02", "end": "2026-11-04"]
        )

        #expect(trip["is_all_day"] as? Bool == true)
        #expect(trip["start"] as? String == "2026-11-02")
        #expect(trip["end"] as? String == "2026-11-04")
        #expect(fixture.source.currentEvents.first?.endDate == Fixtures.date(2026, 11, 5))
    }

    @Test func timesWithAnOffsetAreConverted() async throws {
        let fixture = try await AgentToolboxFixture()

        let event = try await fixture.call(
            .createEvent, ["title": "Call", "start": "2026-11-02T18:00+09:00", "calendar_id": "home"]
        )

        #expect(event["start"] as? String == "2026-11-02T09:00:00Z")
        #expect(event["end"] as? String == "2026-11-02T10:00:00Z")
        #expect(event["calendar"] as? String == "home")
    }

    @Test func updatesAndDeletesTheEventItWasGiven() async throws {
        let fixture = try await AgentToolboxFixture()
        fixture.seed([
            IntentTestSupport.event("Lunch", start: Fixtures.date(2026, 10, 29, hour: 12), hours: 2),
            IntentTestSupport.event("Dinner", start: Fixtures.date(2026, 10, 29, hour: 19))
        ])
        let listed = try await fixture.call(.listEvents, ["query": "lunch"])
        let identifier = try #require((listed["items"] as? [[String: Any]])?.first?["id"] as? String)

        let moved = try await fixture.call(
            .updateEvent, ["event_id": identifier, "start": "2026-10-31T13:00"]
        )
        #expect(moved["end"] as? String == "2026-10-31T15:00:00Z")

        _ = try await fixture.call(.deleteEvent, ["event_id": try #require(moved["id"] as? String)])
        #expect(fixture.source.currentEvents.map(\.title) == ["Dinner"])
    }

    @Test func tellsApartCopiesOfAnInvitationInTwoCalendars() async throws {
        let fixture = try await AgentToolboxFixture()
        let start = Fixtures.date(2026, 10, 30, hour: 9)
        fixture.seed([
            IntentTestSupport.event("Review", start: start, notes: "Work copy"),
            IntentTestSupport.event("Review", start: start, calendarIdentifier: "home", notes: "Home copy")
        ])
        let listed = try await fixture.call(.listEvents, ["calendar_id": "home"])
        let identifier = try #require((listed["items"] as? [[String: Any]])?.first?["id"] as? String)

        #expect(try await fixture.call(.getEvent, ["event_id": identifier])["notes"] as? String == "Home copy")
    }
}
