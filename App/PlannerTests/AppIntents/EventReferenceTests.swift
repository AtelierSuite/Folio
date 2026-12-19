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
        #expect(EventReference.named("歯医者").resolve(in: events, at: now) == .missing)
        #expect(EventReference.named(" ").resolve(in: events, at: now) == .missing)
        #expect(EventReference.named("lunch").resolve(in: [], at: now) == .missing)
        #expect(EventReference.named("lunch").resolve(in: [lunch], at: lunch.endDate) == .missing)
    }

    @Test func matchesPartialNamesWithoutLooseWords() {
        let dentist = IntentTestSupport.event("歯医者の予約", start: Fixtures.date(2026, 11, 1, hour: 15))
        let call = IntentTestSupport.event("Call", start: Fixtures.date(2026, 11, 1, hour: 16))
        let events = [review, lunch, dentist, call]
        #expect(EventReference.named("歯医者").resolve(in: events, at: now) == .event(dentist))
        #expect(EventReference.named("my lunch").resolve(in: events, at: now) == .event(lunch))
        #expect(EventReference.named("ｌｕｎｃｈ with aiko").resolve(in: events, at: now) == .event(lunch))
        #expect(EventReference.named("the meeting with Bob").resolve(in: events, at: now) == .missing)
        #expect(EventReference.named("my current meeting").resolve(in: events, at: now) == .missing)
        #expect(EventReference.named("the call").resolve(in: events, at: now) == .event(call))
    }

    @Test func ignoresSharedParticlesAndWordFragments() {
        for (query, title) in [
            ("the dentist", "The Gym"), ("my dentist", "My Flight"), ("party", "Art"),
            ("teaching", "Tea"), ("病院の予約", "歯医者の予約"), ("田中さんとの会議", "佐藤さんとのランチ")
        ] {
            let event = IntentTestSupport.event(title, start: lunch.startDate)
            #expect(EventReference.named(query).resolve(in: [event], at: now) == .missing)
        }
        let other = IntentTestSupport.event("Lunch", start: lunch.startDate)
        #expect(EventReference.named(lunch.title).resolve(in: [other, lunch], at: now) == .event(lunch))
    }

    @Test func asksAboutSameTitleEventsOnTheSameDay() {
        let morning = IntentTestSupport.event("Team Sync", start: Fixtures.date(2026, 11, 1, hour: 11))
        let evening = IntentTestSupport.event("Team Sync", start: Fixtures.date(2026, 11, 1, hour: 17))
        let tomorrow = IntentTestSupport.event("Team Sync", start: Fixtures.date(2026, 11, 2, hour: 11))
        let calendar = Fixtures.calendar
        let resolution = EventReference.named("team sync")
            .resolve(in: [tomorrow, evening, morning], at: now, calendar: Fixtures.calendar)
        #expect(resolution == .choose([morning, evening]))
        for answer in ["Team Sync at 17:00", "the 5pm one", "１７時の方"] {
            #expect(EventReference.matchingStart(in: answer, options: resolution.events, calendar: calendar) == 1)
        }
        #expect(EventReference.matchingStart(in: "15:00", options: resolution.events, calendar: calendar) == nil)
        let later = EventReference.named("sync").resolve(in: [tomorrow, evening], at: now, calendar: Fixtures.calendar)
        #expect(later == .event(evening))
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
        #expect(EventReference.reply("２", choosingFrom: titles) == .option(1))
        #expect(EventReference.reply(" team sync. ", choosingFrom: titles) == .option(1))
        #expect(EventReference.reply("Lunch", choosingFrom: titles) == .unclear)
        #expect(EventReference.reply("Not Team Sync", choosingFrom: titles) == .unclear)
        #expect(EventReference.reply("the second one", choosingFrom: titles) == .unclear)
        #expect(EventReference.reply("Team Sync at 15:00", choosingFrom: titles) == .unclear)
        #expect(EventReference.reply("4", choosingFrom: titles) == .other)
        #expect(EventReference.reply("None", choosingFrom: ["None", "Lunch"]) == .option(0))
    }

    @Test func refusesChoicesWhoseDigitsSayOtherwise() {
        #expect(EventReference.digits(in: "the second one", allow: 1))
        #expect(EventReference.digits(in: "２番目", allow: 1))
        #expect(EventReference.digits(in: "2番目", allow: 0) == false)
        #expect(EventReference.digits(in: "Lunch at 15:00", allow: 0) == false)
        #expect(EventReference.digits(in: "18時で", allow: 1) == false)
    }
}
