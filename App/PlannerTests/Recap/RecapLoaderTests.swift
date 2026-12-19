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

    @Test func leavesOutTheNextDay() async throws {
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

    @Test func summarySeparatesTheFollowingDayAndSkipsBusyTimes() async throws {
        let date = Fixtures.date(2026, 10, 29)
        let today = [9, 11, 12, 15, 18].map { hour in
            Fixtures.event(local: "Event \(hour)", start: Fixtures.date(2026, 10, 29, hour: hour))
        }
        let morning = Fixtures.date(2026, 10, 30, hour: 9)
        let meeting = Fixtures.event(local: "Meeting", start: morning)
        let summary = try await loader(events: today + [meeting]).summary(date)

        #expect(summary.recap.events == today)
        #expect(summary.highlights == [today[0], today[2], today[4]])
        #expect(summary.tomorrow == [meeting])
        #expect(summary.firstAppointment == meeting)
        let times = summary.availableTimes(calendar: Fixtures.calendar, now: date)
        #expect(!times.contains(morning))
        #expect(!times.contains(morning.addingTimeInterval(1800)))
        #expect(times.contains(morning.addingTimeInterval(3600)))
    }

    @Test func summaryFiltersTomorrowAndKeepsQuietDaysEmpty() async throws {
        let hidden = Fixtures.event(
            local: "Hidden", calendarIdentifier: "work", start: Fixtures.date(2026, 10, 30, hour: 8)
        )
        let summary = try await loader(events: [hidden], focus: FocusFilter(calendarIdentifiers: ["home"]))
            .summary(Fixtures.date(2026, 10, 29))
        #expect(summary.recap.isQuiet)
        #expect(summary.tomorrow.isEmpty)
        #expect(summary.firstAppointment == nil)
    }
}
