import Foundation
import Testing
@testable import Planner

struct RecapLoaderTests {
    private func loader(
        events: [CalendarEvent] = [],
        focus: FocusFilter = .unfiltered
    ) throws -> RecapLoader {
        let focusStorage = FocusFilterStorage(
            defaults: try #require(UserDefaults(suiteName: "RecapLoaderTests.\(UUID().uuidString)"))
        )
        focusStorage.activeFilter = focus
        return RecapLoader(
            source: FakeCalendarDataSource(events: events, reminders: []),
            visibilityStorage: try IntentTestSupport.visibilityStorage(),
            focusFilterStorage: focusStorage,
            calendar: Fixtures.calendar
        )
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
