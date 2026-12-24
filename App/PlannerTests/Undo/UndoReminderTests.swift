import Foundation
import Testing
@testable import Planner

@MainActor
struct UndoReminderTests {
    private let groceries = Fixtures.reminder(local: "Groceries", due: Fixtures.date(2026, 10, 29, hour: 17))

    @Test func deleteHidesTheReminderUntilTheToastExpires() async throws {
        let context = try await UndoTestContext(reminders: [groceries])
        try await context.coordinator.deleteReminder(groceries)

        #expect(await context.visibleReminderTitles().isEmpty)
        #expect(context.source.storedReminders.count == 1)
        context.coordinator.expireToast()
        await context.coordinator.settle()
        #expect(context.source.storedReminders.isEmpty)
    }

    @Test func undoingADeleteKeepsTheSameReminder() async throws {
        let context = try await UndoTestContext(reminders: [groceries])
        try await context.coordinator.deleteReminder(groceries)
        context.coordinator.undoToast()
        await context.coordinator.commitPending()

        #expect(context.source.storedReminders.map(\.reference) == [groceries.reference])
        #expect(await context.visibleReminderTitles() == ["Groceries"])
    }

    @Test func editsSaveImmediatelyAndUndoSavesTheOldValues() async throws {
        let context = try await UndoTestContext(reminders: [groceries])
        var draft = ReminderDraft(groceries)
        draft.title = "Groceries and flowers"
        try await context.coordinator.updateReminder(groceries, with: draft)

        #expect(context.source.storedReminders.map(\.title) == ["Groceries and flowers"])
        await context.undo()
        #expect(context.source.storedReminders.map(\.title) == ["Groceries"])
        await context.redo()
        #expect(context.source.storedReminders.map(\.title) == ["Groceries and flowers"])
    }

    @Test func completingCanBeUndone() async throws {
        let context = try await UndoTestContext(reminders: [groceries])
        try await context.coordinator.setCompleted(true, for: groceries)

        #expect(context.source.completedReminderIdentifiers["Groceries"] == true)
        #expect(context.coordinator.toast?.action == .complete)
        context.coordinator.undoToast()
        await context.coordinator.settle()
        #expect(context.source.completedReminderIdentifiers["Groceries"] == false)
    }

    private var weekly: ReminderItem {
        var draft = ReminderDraft(groceries)
        draft.recurrence = ReminderRecurrence(frequency: .weekly)
        return groceries.applying(draft)
    }

    @Test func undoingARecurringCompletionRestoresTheSeries() async throws {
        let context = try await UndoTestContext(reminders: [weekly])
        let occurrence = try #require(try await context.coordinator.setCompleted(true, for: weekly))

        #expect(occurrence.isCompleted)
        #expect(occurrence.id != weekly.id)
        #expect(occurrence.dueDate == weekly.dueDate)
        await context.undo()
        #expect(context.source.storedReminders == [weekly])
        await context.redo()
        #expect(context.source.storedReminders.count == 2)
        await context.undo()
        #expect(context.source.storedReminders == [weekly])
    }

    @Test func reopeningACompletedOccurrenceRestoresTheSeries() async throws {
        let context = try await UndoTestContext(reminders: [weekly])
        let occurrence = try #require(try await context.coordinator.setCompleted(true, for: weekly))
        try await context.coordinator.reopen(occurrence, of: weekly)

        #expect(context.source.storedReminders == [weekly])
        #expect(context.coordinator.toast?.action == .uncomplete)
        await context.undo()
        #expect(context.source.storedReminders.count == 2)
    }

    @Test func movingSeveralRemindersIsOneUndoableChange() async throws {
        let timed = Fixtures.reminder(local: "Call", due: Fixtures.date(2026, 10, 29, hour: 17))
        var allDay = Fixtures.reminder(local: "Laundry", due: Fixtures.date(2026, 10, 27))
        allDay = ReminderItem(
            reference: allDay.reference, listIdentifier: allDay.listIdentifier, title: allDay.title,
            dueDate: allDay.dueDate, hasDueTime: false
        )
        let timedWithTime = ReminderItem(
            reference: timed.reference, listIdentifier: timed.listIdentifier, title: timed.title,
            dueDate: timed.dueDate, hasDueTime: true
        )
        let context = try await UndoTestContext(reminders: [timedWithTime, allDay])

        try await context.coordinator.moveReminders(
            [timedWithTime, allDay], toDay: Fixtures.date(2026, 10, 30), calendar: Fixtures.calendar
        )

        #expect(Set(context.source.storedReminders.compactMap(\.dueDate)) == [
            Fixtures.date(2026, 10, 30, hour: 17), Fixtures.date(2026, 10, 30)
        ])
        #expect(context.coordinator.toast?.action == .move(.reminder))
        await context.undo()
        #expect(Set(context.source.storedReminders.compactMap(\.dueDate)) == [
            Fixtures.date(2026, 10, 29, hour: 17), Fixtures.date(2026, 10, 27)
        ])
    }
}
