import Foundation
@testable import Planner
import Testing

struct AssociatedRemindersTests {
    private let event = Fixtures.event(local: "Meeting", start: Fixtures.date(2026, 12, 21, hour: 17))

    @Test func groupsSingleReminderDuringEvent() {
        let result = associations([event], due: event.startDate.addingTimeInterval(1800))
        #expect(result.byEvent[event.id]?.count == 1)
        #expect(result.standalone.isEmpty)
    }

    @Test func reminderAtEndBelongsToEvent() {
        let result = associations([event], due: event.endDate)
        #expect(result.byEvent[event.id]?.count == 1)
        #expect(result.standalone.isEmpty)
    }

    @Test func reminderAfterEndStaysStandalone() {
        let result = associations([event], due: event.endDate.addingTimeInterval(60))
        #expect(result.byEvent.isEmpty)
        #expect(result.standalone.count == 1)
    }

    @Test func reminderAtSharedBoundaryBelongsToNextEvent() {
        let next = Fixtures.event(local: "Dinner", start: event.endDate)
        let result = associations([event, next], due: event.endDate)
        #expect(result.byEvent[event.id] == nil)
        #expect(result.byEvent[next.id]?.count == 1)
        #expect(result.standalone.isEmpty)
    }

    @MainActor
    @Test func eventDetailsRespectGroupingForOneReminder() async throws {
        let overnight = Fixtures.event(local: "Evening", start: event.startDate, hours: 7)
        let defaults = try #require(UserDefaults(suiteName: "AssociatedRemindersTests.\(UUID().uuidString)"))
        let reminder = ReminderItem(
            reference: Fixtures.reference(local: "call"), listIdentifier: "list", title: "Call",
            dueDate: overnight.endDate, hasDueTime: true
        )
        let source = FakeCalendarDataSource(
            events: [overnight], reminders: [reminder],
            calendars: [Fixtures.plannerCalendar("calendar-1"), Fixtures.plannerCalendar("list", kind: .reminder)]
        )
        let today = Fixtures.calendar.startOfDay(for: event.startDate)
        let store = await CalendarStore(
            source: source,
            policy: CacheWindowPolicy(paddingWeeks: 1, calendar: Fixtures.calendar),
            visibilityStorage: CalendarVisibilityStorage(defaults: defaults),
            reminderSettings: ReminderSettings(defaults: defaults),
            now: { today }
        ).loaded()
        store.setGroupsRemindersWithEvents(true)
        let grouped = await store.associatedReminders(for: overnight, calendar: Fixtures.calendar)
        #expect(grouped == [reminder])
        store.setGroupsRemindersWithEvents(false)
        let disabled = await store.associatedReminders(for: overnight, calendar: Fixtures.calendar)
        #expect(disabled.isEmpty)
    }

    private func associations(_ events: [CalendarEvent], due: Date) -> AssociatedReminders {
        let reminder = ReminderItem(
            reference: Fixtures.reference(), listIdentifier: "list", title: "Call", dueDate: due, hasDueTime: true
        )
        let groups = EventDuplicateDetector(calendar: Fixtures.calendar).groups(in: events)
        return AssociatedReminders(groups: groups, reminders: [reminder])
    }
}
