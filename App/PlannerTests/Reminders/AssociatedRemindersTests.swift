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

    @Test func reminderDuringCompactedMultiDayEventStaysOnTheTimeline() async throws {
        let trip = Fixtures.event(local: "Trip", start: event.startDate, hours: 48)
        let due = event.startDate.addingTimeInterval(20 * 3600)
        let reminder = reminder(due: due)
        let days = TimelineDays(startingOn: due, count: 1, calendar: Fixtures.calendar)
        var engine = TimelineLayoutEngine(days: days)
        let expanded = await engine.contents(events: [trip], reminders: [reminder])
        #expect(expanded.entries.map(\.kind) == [.event])

        engine.compactsMultiDayEvents = true
        let compact = await engine.contents(events: [trip], reminders: [reminder])
        #expect(compact.layout.allDayPlacements.map(\.entry.id) == [trip.id])
        #expect(compact.layout.timedPlacements.map(\.entry.id) == [TimelineEntry.reminderIdentifier(for: reminder)])
        #expect(compact.entries.first?.associatedReminderCount == 0)
    }

    @Test func compactedMultiDayEventLeavesReminderToShorterEvent() {
        let trip = Fixtures.event(local: "Trip", start: event.startDate.addingTimeInterval(-24 * 3600), hours: 72)
        let due = event.startDate.addingTimeInterval(1800)
        let result = associations([trip, event], due: due, compactsMultiDayEvents: true)
        #expect(result.byEvent[trip.id] == nil)
        #expect(result.byEvent[event.id]?.count == 1)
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

    private func reminder(due: Date) -> ReminderItem {
        ReminderItem(
            reference: Fixtures.reference(), listIdentifier: "list", title: "Call", dueDate: due, hasDueTime: true
        )
    }

    private func associations(
        _ events: [CalendarEvent], due: Date, compactsMultiDayEvents: Bool = false
    ) -> AssociatedReminders {
        let groups = EventDuplicateDetector(calendar: Fixtures.calendar).groups(in: events)
        return AssociatedReminders(
            groups: groups,
            reminders: [reminder(due: due)],
            compactsMultiDayEvents: compactsMultiDayEvents,
            calendar: Fixtures.calendar
        )
    }
}
