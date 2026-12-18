import Foundation
import Testing
@testable import Planner

struct AssociatedRemindersTests {
    private let start = Fixtures.date(2026, 12, 18, hour: 9)

    private func timed(_ name: String, seconds: Double = 0) -> ReminderItem {
        ReminderItem(
            reference: Fixtures.reference(local: name), listIdentifier: "list", title: name,
            dueDate: start.addingTimeInterval(seconds), hasDueTime: true
        )
    }

    @Test func groupsOnlyTheMatchingMinuteAndPreservesOrder() {
        let event = Fixtures.event(local: "Meeting", start: start)
        var carried = timed("Carried")
        carried.carriedForwardDate = start
        let reminders = [
            timed("First"), timed("Later", seconds: 60), carried, timed("Second", seconds: 59),
            Fixtures.reminder(local: "Untimed", due: start)
        ]
        let groups = EventDuplicateDetector(calendar: Fixtures.calendar).groups(in: [event])
        let result = AssociatedReminders(groups: groups, reminders: reminders)
        #expect(result.byEvent[event.id]?.map(\.title) == ["First", "Second"])
        #expect(result.standalone.map(\.title) == ["Later", "Carried", "Untimed"])
        let entries = AssociatedReminders.entries(events: [event], reminders: reminders, calendar: Fixtures.calendar)
        #expect(entries.first?.associatedReminderCount == 2)
        #expect(entries.count == 4)
    }

    @Test func keepsSingleAndAmbiguousRemindersSeparate() {
        let events = ["Meeting", "Lunch"].map { Fixtures.event(local: $0, start: start) }
        let reminders = [timed("First"), timed("Second")]
        let detector = EventDuplicateDetector(calendar: Fixtures.calendar)
        let single = AssociatedReminders(groups: detector.groups(in: [events[0]]), reminders: [reminders[0]])
        #expect(single.standalone == [reminders[0]])
        let ambiguous = AssociatedReminders(groups: detector.groups(in: events), reminders: reminders)
        #expect(ambiguous.standalone == reminders)
        #expect(ambiguous.byEvent.isEmpty)
    }

    @MainActor
    @Test func detailsRespectAccessAndShowTheSameChecklist() async {
        let event = Fixtures.event(local: "Meeting", start: start)
        let reminders = [timed("First"), timed("Second")]
        let source = FakeCalendarDataSource(events: [event], reminders: reminders)
        let store = CalendarStore(source: source, now: { [start] in start })
        let loaded = await store.associatedReminders(for: event, calendar: Fixtures.calendar)
        #expect(Set(loaded) == Set(reminders))

        source.setAuthorization(.denied, for: .reminder)
        let denied = CalendarStore(source: source)
        #expect(await denied.associatedReminders(for: event, calendar: Fixtures.calendar).isEmpty)
        #expect(source.requestedKinds.isEmpty)
    }
}
