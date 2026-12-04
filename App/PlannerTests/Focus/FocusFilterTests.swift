import Foundation
import Testing
@testable import Planner

@MainActor
struct FocusFilterTests {
    private let today = DateInterval(start: Fixtures.date(2026, 10, 29), end: Fixtures.date(2026, 10, 30))

    private func makeDefaults() throws -> UserDefaults {
        try #require(UserDefaults(suiteName: "FocusFilterTests.\(UUID().uuidString)"))
    }

    private func makeSource() -> FakeCalendarDataSource {
        FakeCalendarDataSource(
            events: [
                Fixtures.event(
                    local: "meeting", calendarIdentifier: "work", start: Fixtures.date(2026, 10, 29, hour: 9)
                ),
                Fixtures.event(
                    local: "gym", calendarIdentifier: "home", start: Fixtures.date(2026, 10, 29, hour: 18)
                )
            ],
            calendars: [Fixtures.plannerCalendar("work"), Fixtures.plannerCalendar("home")]
        )
    }

    @Test func emptySelectionsMeanEverything() {
        let filter = FocusFilter(calendarIdentifiers: [], reminderListIdentifiers: [])
        #expect(filter.isUnfiltered)
        #expect(filter.showsEvent(inCalendar: "work"))
        #expect(filter.showsReminder(inList: "groceries"))
    }

    @Test func selectionsAndSwitchesLimitWhatIsShown() {
        let filter = FocusFilter(calendarIdentifiers: ["work"], showsReminders: false)
        #expect(filter.showsEvent(inCalendar: "work"))
        #expect(!filter.showsEvent(inCalendar: "home"))
        #expect(!filter.showsReminder(inList: "groceries"))
        #expect(!FocusFilter(showsEvents: false).showsEvent(inCalendar: "work"))
    }

    @Test func storageRoundTripsAndClearsWhenUnfiltered() throws {
        let storage = FocusFilterStorage(defaults: try makeDefaults())
        #expect(storage.activeFilter == .unfiltered)
        let filter = FocusFilter(calendarIdentifiers: ["work"], showsSleep: false)
        storage.activeFilter = filter
        #expect(storage.activeFilter == filter)
        storage.activeFilter = .unfiltered
        #expect(storage.activeFilter == .unfiltered)
    }

    @Test func storeShowsOnlyFocusedCalendarsAfterReload() async throws {
        let defaults = try makeDefaults()
        let focusStorage = FocusFilterStorage(defaults: defaults)
        let store = await CalendarStore(
            source: makeSource(),
            policy: CacheWindowPolicy(paddingWeeks: 1, calendar: Fixtures.calendar),
            visibilityStorage: CalendarVisibilityStorage(defaults: defaults),
            focusFilterStorage: focusStorage
        ).loaded()
        #expect(await store.events(in: today).count == 2)

        focusStorage.activeFilter = FocusFilter(calendarIdentifiers: ["work"])
        let revision = store.contentRevision
        store.reloadFocusFilter()
        #expect(store.contentRevision == revision + 1)
        #expect(await store.events(in: today).map(\.title) == ["meeting"])
        #expect(await store.scheduledEvents(in: today).count == 2)

        focusStorage.activeFilter = .unfiltered
        store.reloadFocusFilter()
        #expect(await store.events(in: today).count == 2)
    }
}
