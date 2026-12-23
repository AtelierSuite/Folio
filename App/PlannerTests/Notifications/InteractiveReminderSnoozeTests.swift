import Foundation
import Testing
import UserNotifications
@testable import Planner

@MainActor
struct InteractiveReminderSnoozeTests {
    private let due = NotificationFixtures.hours(1)
    private let snoozes = FakeSnoozeClient()

    private func plan(
        _ reminders: [ReminderItem],
        activeStarts: [Date] = [],
        snoozed: [String: Date] = [:],
        after now: Date? = nil
    ) -> [ReminderActivityPlan.Group] {
        ReminderActivityPlan(
            reminders: reminders, now: now ?? due.addingTimeInterval(60), activeStarts: activeStarts, snoozed: snoozed
        ).groups
    }

    @Test func snoozedReminderStaysOutOfTheRunningActivity() throws {
        let reminders = ["one", "two", "three", "four"].map { NotificationFixtures.reminder($0, due: due) }
        let group = try #require(plan(reminders, activeStarts: [due], snoozed: ["one": due]).first)
        #expect(Set(group.entries.map(\.id)) == ["two", "three", "four"])
        #expect(group.overflow == 0)
        #expect(group.snoozed == ["one": due])
    }

    @Test func activityEndsWhenItsOnlyReminderIsSnoozed() {
        let reminder = NotificationFixtures.reminder("one", due: due)
        #expect(plan([reminder], activeStarts: [due], snoozed: ["one": due]).isEmpty)
    }

    @Test func reschedulingASnoozedReminderBringsItBack() {
        let moved = NotificationFixtures.reminder("one", due: due.addingTimeInterval(300))
        let groups = plan([moved], activeStarts: [due], snoozed: ["one": due])
        #expect(groups.flatMap(\.entries).map(\.id) == ["one"])
    }

    @Test func onlyRemindersThatHaveAlertedCanSnooze() throws {
        let reminders = [
            NotificationFixtures.reminder("first", due: due),
            NotificationFixtures.reminder("later", due: due.addingTimeInterval(300))
        ]
        let group = try #require(plan(reminders, after: NotificationFixtures.now).first)
        #expect(group.entries.filter(group.canSnooze).map(\.id) == ["first"])
    }

    private func snoozer(_ reminders: [ReminderItem], client: any NotificationSnoozeClient) -> ReminderSnoozer {
        var planner = NotificationFixtures.planner()
        planner.styleResolver = { _ in .timeSensitive }
        return ReminderSnoozer(
            source: FakeCalendarDataSource(reminders: reminders), snoozes: client, planner: planner, now: due
        )
    }

    @Test func snoozingSchedulesTheReminderAgain() async throws {
        let snoozer = snoozer([NotificationFixtures.reminder("one", due: due)], client: snoozes)
        #expect(try await snoozer.snooze(reminderIdentifier: "one", due: due, minutes: 10) == due)
        #expect(snoozes.snoozes.map(\.fireDate) == [due.addingTimeInterval(600)])
    }

    @Test func snoozedNotificationIsTimeSensitiveWithSoundAndActions() async throws {
        let client = CapturingSnoozeClient()
        let snoozer = snoozer([NotificationFixtures.reminder("one", due: due)], client: client)
        _ = try await snoozer.snooze(reminderIdentifier: "one", due: due, minutes: 10)
        let content = try #require(client.scheduledContents.first)
        #expect(content.title == "one")
        #expect(content.sound != nil)
        #expect(content.interruptionLevel == .timeSensitive)
        #expect(content.categoryIdentifier == NotificationCategory.reminder.identifier(joining: nil))
    }

    @Test func rescheduledOrMissingReminderIsNotSnoozed() async throws {
        let snoozer = snoozer(
            [NotificationFixtures.reminder("moved", due: due.addingTimeInterval(300))], client: snoozes
        )
        #expect(try await snoozer.snooze(reminderIdentifier: "moved", due: due, minutes: 10) == nil)
        #expect(try await snoozer.snooze(reminderIdentifier: "gone", due: due, minutes: 10) == nil)
        #expect(snoozes.snoozes.isEmpty)
    }
}
