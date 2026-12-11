import Foundation
import Testing
@testable import Planner

struct RecapLoaderTests {
    private func loader(
        events: [CalendarEvent] = [],
        reminders: [ReminderItem] = [],
        focus: FocusFilter = .unfiltered
    ) throws -> RecapLoader {
        let focusStorage = FocusFilterStorage(
            defaults: try #require(UserDefaults(suiteName: "RecapLoaderTests.\(UUID().uuidString)"))
        )
        focusStorage.activeFilter = focus
        return RecapLoader(
            source: FakeCalendarDataSource(events: events, reminders: reminders),
            visibilityStorage: try IntentTestSupport.visibilityStorage(),
            focusFilterStorage: focusStorage,
            calendar: Fixtures.calendar
        )
    }

    private func completed(_ title: String, at date: Date, due: Date?) -> ReminderItem {
        ReminderItem(
            reference: Fixtures.reference(external: "external-\(title)", local: title, title: title),
            listIdentifier: "list-1",
            title: title,
            dueDate: due,
            isCompleted: true,
            completionDate: date
        )
    }

    @Test func splitsTheDayFromTheNextOne() async throws {
        let lunch = Fixtures.event(local: "Lunch", start: Fixtures.date(2026, 10, 29, hour: 12))
        let standup = Fixtures.event(local: "Standup", start: Fixtures.date(2026, 10, 29, hour: 9))
        let flight = Fixtures.event(local: "Flight", start: Fixtures.date(2026, 10, 30, hour: 8))
        let overdue = Fixtures.reminder(local: "Call plumber", due: Fixtures.date(2026, 10, 27, hour: 9))
        let dueToday = Fixtures.reminder(local: "Pay rent", due: Fixtures.date(2026, 10, 29, hour: 17))
        let dueTomorrow = Fixtures.reminder(local: "Pack", due: Fixtures.date(2026, 10, 30, hour: 7))
        let undated = Fixtures.reminder(local: "Someday", due: nil)
        let doneToday = completed("Gym", at: Fixtures.date(2026, 10, 29, hour: 7), due: nil)
        let doneYesterday = completed("Laundry", at: Fixtures.date(2026, 10, 28, hour: 20), due: nil)

        let recap = try await loader(
            events: [lunch, standup, flight],
            reminders: [overdue, dueToday, dueTomorrow, undated, doneToday, doneYesterday]
        ).day(Fixtures.date(2026, 10, 29, hour: 21))

        #expect(recap.events == [standup, lunch])
        #expect(recap.openReminders == [overdue, dueToday])
        #expect(recap.completedReminders == [doneToday])
        #expect(recap.nextDayEvents == [flight])
        #expect(recap.nextDayReminders == [dueTomorrow])
        #expect(!recap.isQuiet)
    }

    @Test func followsTheFocusFilter() async throws {
        let work = Fixtures.event(
            local: "Review", calendarIdentifier: "work", start: Fixtures.date(2026, 10, 29, hour: 9)
        )
        let home = Fixtures.event(
            local: "Dinner", calendarIdentifier: "home", start: Fixtures.date(2026, 10, 29, hour: 19)
        )
        let focus = FocusFilter(calendarIdentifiers: ["home"])

        let recap = try await loader(events: [work, home], focus: focus).day(Fixtures.date(2026, 10, 29, hour: 21))

        #expect(recap.events == [home])
    }

    @Test func aDayWithNothingInItIsQuiet() async throws {
        let recap = try await loader().day(Fixtures.date(2026, 10, 29, hour: 21))

        #expect(recap.isQuiet)
    }
}
