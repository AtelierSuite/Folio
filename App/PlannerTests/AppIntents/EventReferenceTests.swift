import Foundation
import Testing
@testable import Planner

struct EventReferenceTests {
    private let now = Fixtures.date(2026, 11, 1, hour: 10).addingTimeInterval(1800)
    private let review = IntentTestSupport.event("Design Review", start: Fixtures.date(2026, 11, 1, hour: 10))
    private let lunch = IntentTestSupport.event("Lunch with Aiko", start: Fixtures.date(2026, 11, 1, hour: 12))
    private let dinner = IntentTestSupport.event("Dinner", start: Fixtures.date(2026, 11, 1, hour: 19))
    private let allDay = ArrivalFixtures.event("Holiday", start: Fixtures.date(2026, 11, 1), isAllDay: true)
    private var sync: CalendarEvent { IntentTestSupport.event("Team Sync", start: now.addingTimeInterval(-900)) }

    @Test func findsTheOnlyEventHappeningNow() {
        #expect(EventReference.current.resolve(in: [allDay, lunch, review, review], at: now) == .event(review))
        #expect(EventReference.current.resolve(in: [allDay, lunch], at: now) == .missing)
        #expect(EventReference.current.resolve(in: [review], at: review.endDate) == .missing)
    }

    @Test func offersEveryEventHappeningNowInOrder() {
        let twin = IntentTestSupport.event("Design Review", start: now.addingTimeInterval(-60))
        let resolution = EventReference.current.resolve(in: [twin, sync, lunch, review], at: now)
        #expect(resolution == .choose([review, sync, twin]))
    }

    @Test func findsTheNextEventToStart() {
        #expect(EventReference.next.resolve(in: [dinner, review, lunch], at: now) == .event(lunch))
        let clash = IntentTestSupport.event("Call", start: lunch.startDate)
        #expect(EventReference.next.resolve(in: [lunch, clash, dinner], at: now) == .choose([clash, lunch]))
        #expect(EventReference.next.resolve(in: [review], at: now) == .missing)
    }

    @Test func matchesNamedEventsByTitle() {
        let events = [review, lunch, dinner]
        #expect(EventReference.named("lunch").resolve(in: events, at: now) == .event(lunch))
        #expect(EventReference.named("the design review meeting").resolve(in: events, at: now) == .event(review))
        let tomorrow = IntentTestSupport.event("Lunch with Aiko", start: Fixtures.date(2026, 11, 2, hour: 12))
        #expect(EventReference.named("lunch").resolve(in: [tomorrow, lunch], at: now) == .event(lunch))
        let other = IntentTestSupport.event("Lunch with Ken", start: Fixtures.date(2026, 11, 2, hour: 12))
        #expect(EventReference.named("lunch").resolve(in: [other, lunch], at: now) == .choose([lunch, other]))
        #expect(EventReference.named("歯医者").resolve(in: events, at: now) == .unmatched(events))
        #expect(EventReference.named(" ").resolve(in: events, at: now) == .unmatched(events))
        #expect(EventReference.named("lunch").resolve(in: [], at: now) == .missing)
        #expect(EventReference.named("lunch").resolve(in: [lunch], at: lunch.endDate) == .missing)
    }

    @Test func countsFromTheChosenBoundary() {
        let debrief = IntentTestSupport.event("Debrief", start: review.endDate)
        #expect(EventReference.time(for: review, boundary: .end, offsetMinutes: 0) == review.endDate)
        #expect(EventReference.time(for: debrief, boundary: .start, offsetMinutes: 0) == review.endDate)
        #expect(EventReference.time(for: review, boundary: .end, offsetMinutes: -10)
            == review.endDate.addingTimeInterval(-600))
        #expect(EventReference.time(for: review, boundary: .start, offsetMinutes: 15)
            == review.startDate.addingTimeInterval(900))
    }

    @Test func readsOnlyClearRepliesWithoutAModel() {
        let titles = ["Lunch", "Team Sync", "Lunch"]
        #expect(EventReference.reply("2", choosingFrom: titles) == .option(1))
        #expect(EventReference.reply(" team sync. ", choosingFrom: titles) == .option(1))
        #expect(EventReference.reply("Lunch", choosingFrom: titles) == .unclear)
        #expect(EventReference.reply("Not Team Sync", choosingFrom: titles) == .unclear)
        #expect(EventReference.reply("the second one", choosingFrom: titles) == .unclear)
        #expect(EventReference.reply("Team Sync at 15:00", choosingFrom: titles) == .other)
        #expect(EventReference.reply("4", choosingFrom: titles) == .other)
        #expect(EventReference.reply("18時で", choosingFrom: titles) == .other)
        #expect(EventReference.reply("None", choosingFrom: ["None", "Lunch"]) == .option(0))
    }
}
