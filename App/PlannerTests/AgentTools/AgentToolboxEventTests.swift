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

    @Test func neverChangesTheCopyInAnotherCalendar() async throws {
        let fixture = try await AgentToolboxFixture()
        let start = Fixtures.date(2026, 10, 30, hour: 9)
        for occurrence in [nil, start] {
            let work = IntentTestSupport.event("Review", start: start, occurrence: occurrence)
            let home = IntentTestSupport.event(
                "Review", start: start, calendarIdentifier: "home", occurrence: occurrence
            )
            fixture.seed([work, home])
            let listed = try await fixture.call(.listEvents, ["calendar_id": "home"])
            let identifier = try #require((listed["items"] as? [[String: Any]])?.first?["id"] as? String)
            fixture.seed([work])

            for (tool, arguments) in [
                (AgentToolName.getEvent, [:]), (.updateEvent, ["title": "Changed"]), (.deleteEvent, [:])
            ] {
                await #expect(throws: PlannerIntentError.eventNotFound) {
                    _ = try await fixture.call(tool, arguments.merging(["event_id": identifier]) { _, new in new })
                }
            }
            let actions = EventIntentActions(
                store: fixture.toolbox.calendarStore, calendar: Fixtures.calendar, staysInCalendar: true
            )
            await #expect(throws: PlannerIntentError.eventNotFound) { try await actions.deleteEvent(EventEntity(home)) }
        }
        #expect(fixture.source.eventWriteCalls.isEmpty)
    }

    @Test func stillFindsAnEventThatMovedToAnotherDay() async throws {
        let fixture = try await AgentToolboxFixture()
        fixture.seed([IntentTestSupport.event("Review", start: Fixtures.date(2026, 10, 30, hour: 9))])
        let listed = try await fixture.call(.listEvents)
        let identifier = try #require((listed["items"] as? [[String: Any]])?.first?["id"] as? String)
        fixture.seed([IntentTestSupport.event("Review", start: Fixtures.date(2026, 11, 12, hour: 9))])

        let found = try await fixture.call(.getEvent, ["event_id": identifier])

        #expect((found["event"] as? [String: Any])?["start"] as? String == "2026-11-12T09:00:00Z")
    }

    @Test func changesOnlyTheGivenOccurrenceOfARecurringEvent() async throws {
        let fixture = try await AgentToolboxFixture()
        fixture.seed((29...31).map { day in
            let start = Fixtures.date(2026, 10, day, hour: 11)
            return IntentTestSupport.event("Standup", start: start, occurrence: start)
        })
        let listed = try await fixture.call(.listEvents)
        let identifiers = try #require(listed["items"] as? [[String: Any]]).compactMap { $0["id"] as? String }

        _ = try await fixture.call(.updateEvent, ["event_id": identifiers[1], "title": "Retro"])
        #expect(fixture.source.currentEvents.map(\.title) == ["Standup", "Retro", "Standup"])
        _ = try await fixture.call(.deleteEvent, ["event_id": identifiers[0]])

        #expect(fixture.source.currentEvents.map(\.title) == ["Retro", "Standup"])
        for tool in [AgentToolName.updateEvent, .deleteEvent] {
            #expect(tool.definition.description.contains("only this occurrence"))
        }
    }

    @Test func movingAnAllDayEventOntoAShortDayKeepsItOneDayLong() async throws {
        var berlin = Fixtures.calendar
        berlin.timeZone = try #require(TimeZone(identifier: "Europe/Berlin"))
        let fixture = try await AgentToolboxFixture(calendar: { [berlin] in berlin })
        let created = try await fixture.call(.createEvent, ["title": "Trip", "start": "2027-03-20"])

        let moved = try await fixture.call(
            .updateEvent, ["event_id": try #require(created["id"] as? String), "start": "2027-03-28"]
        )

        #expect(moved["start"] as? String == "2027-03-28")
        #expect(moved["end"] as? String == "2027-03-28")
    }

    @Test(arguments: [
        ("2026-11-02", ["end": "2026-11-01"]), ("2026-11-02", ["start": "2026-11-05", "end": "2026-11-04"]),
        ("2026-11-02T10:00", ["end": "2026-11-02T09:00"]),
        ("2026-11-02T10:00", ["start": "2026-11-05T10:00", "end": "2026-11-04T10:00"])
    ])
    func refusesAnEndBeforeTheStart(start: String, changes: [String: String]) async throws {
        let fixture = try await AgentToolboxFixture()
        let created = try await fixture.call(.createEvent, ["title": "Trip", "start": start])
        let identifier = try #require(created["id"] as? String)

        await #expect(throws: PlannerIntentError.invalidDates) {
            _ = try await fixture.call(.updateEvent, changes.merging(["event_id": identifier]) { _, new in new })
        }
        #expect(fixture.source.eventWriteCalls.count == 1)
    }

    @Test func anAllDayEventCanEndOnTheDayItStarts() async throws {
        let fixture = try await AgentToolboxFixture()
        let created = try await fixture.call(
            .createEvent, ["title": "Trip", "start": "2026-11-02", "end": "2026-11-04"]
        )

        let updated = try await fixture.call(
            .updateEvent, ["event_id": try #require(created["id"] as? String), "end": "2026-11-02"]
        )

        #expect(updated["start"] as? String == "2026-11-02")
        #expect(updated["end"] as? String == "2026-11-02")
    }
}
