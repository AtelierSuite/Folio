import Foundation
import Testing
@testable import Planner

struct AssociatedRemindersTests {
    private let start = Fixtures.date(2026, 12, 18, hour: 9)

    private func timed(
        _ name: String, seconds: Double = 0, priority: Int = 0, completed: Bool = false
    ) -> ReminderItem {
        ReminderItem(
            reference: Fixtures.reference(local: name), listIdentifier: "list", title: name,
            dueDate: start.addingTimeInterval(seconds), hasDueTime: true, isCompleted: completed, priority: priority
        )
    }

    @Test func groupsAcrossDurationAndPreservesOrder() {
        let event = Fixtures.event(local: "Meeting", start: start)
        var carried = timed("Carried")
        carried.carriedForwardDate = start
        let reminders = [
            timed("First"), timed("Later", seconds: 3600), carried, timed("Second", seconds: 3599),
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

    @Test func timelineReflectsHighestOpenPriorityAndStandalonePriority() {
        let event = Fixtures.event(local: "Meeting", start: start)
        let reminders = [
            timed("None"), timed("Low", priority: 9), timed("Medium", priority: 5),
            timed("Finished", priority: 1, completed: true), timed("Later", seconds: 3600, priority: 2)
        ]
        let entries = AssociatedReminders.entries(events: [event], reminders: reminders, calendar: Fixtures.calendar)
        #expect(entries.map(\.reminderPriority) == [.medium, .high])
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

    @Test func exactStartsWinAndAmbiguousInteriorsStaySeparate() {
        let first = Fixtures.event(local: "First", start: start)
        let second = Fixtures.event(local: "Second", start: start.addingTimeInterval(1800))
        let groups = EventDuplicateDetector(calendar: Fixtures.calendar).groups(in: [second, first])
        let reminders = [
            timed("Before", seconds: -60), timed("Start"), timed("Early", seconds: 900),
            timed("Exact", seconds: 1800), timed("Overlap", seconds: 2400),
            timed("Late", seconds: 3600), timed("End", seconds: 5400)
        ]
        let result = AssociatedReminders(groups: groups, reminders: reminders)
        #expect(result.byEvent[first.id]?.map(\.title) == ["Start", "Early"])
        #expect(result.byEvent[second.id]?.map(\.title) == ["Exact", "Late"])
        #expect(result.standalone.map(\.title) == ["Before", "Overlap", "End"])
    }

    @Test func backToBackEventsDoNotShareTheBoundary() {
        let first = Fixtures.event(local: "First", start: start)
        let second = Fixtures.event(local: "Second", start: first.endDate)
        let groups = EventDuplicateDetector(calendar: Fixtures.calendar).groups(in: [first, second])
        let reminders = [timed("Alone"), timed("Boundary", seconds: 3600), timed("Inside", seconds: 4500)]
        let result = AssociatedReminders(groups: groups, reminders: reminders)
        #expect(result.byEvent[second.id]?.map(\.title) == ["Boundary", "Inside"])
        #expect(result.standalone.map(\.title) == ["Alone"])
    }

    @MainActor
    @Test func overnightDetailsIncludeBothDays() async {
        let event = Fixtures.event(local: "Overnight", start: start, hours: 18)
        let reminders = [timed("Evening", seconds: 36000), timed("Next day", seconds: 60000)]
        let source = FakeCalendarDataSource(events: [event], reminders: reminders)
        let store = CalendarStore(source: source, now: { [start] in start })
        let loaded = await store.associatedReminders(for: event, calendar: Fixtures.calendar)
        #expect(Set(loaded) == Set(reminders))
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

    @MainActor
    @Test func disablingGroupingKeepsRemindersStandaloneAndPersists() async throws {
        let event = Fixtures.event(local: "Meeting", start: start)
        let reminders = [timed("First"), timed("Second")]
        let entries = AssociatedReminders.entries(
            events: [event], reminders: reminders, calendar: Fixtures.calendar, grouping: false
        )
        #expect(entries.first?.associatedReminderCount == 0)
        #expect(entries.count == 3)

        let defaults = try #require(UserDefaults(suiteName: "AssociatedRemindersTests.\(UUID().uuidString)"))
        let source = FakeCalendarDataSource(events: [event], reminders: reminders)
        let store = CalendarStore(
            source: source, reminderSettings: ReminderSettings(defaults: defaults), now: { [start] in start }
        )
        #expect(store.groupsRemindersWithEvents)
        let initialRevision = store.contentRevision
        store.setGroupsRemindersWithEvents(false)
        #expect(!store.groupsRemindersWithEvents)
        #expect(store.contentRevision == initialRevision + 1)
        #expect(await store.associatedReminders(for: event, calendar: Fixtures.calendar).isEmpty)
        #expect(source.requestedKinds.isEmpty)

        let reloaded = CalendarStore(source: source, reminderSettings: ReminderSettings(defaults: defaults))
        #expect(!reloaded.groupsRemindersWithEvents)
        ReminderSettings(defaults: defaults).groupsWithEvents = true
        reloaded.reloadDisplaySettings()
        #expect(reloaded.groupsRemindersWithEvents)
    }
}
