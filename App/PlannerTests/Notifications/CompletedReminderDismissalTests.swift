import Foundation
import Testing
@testable import Planner

@MainActor
struct CompletedReminderDismissalTests {
    private func makeScheduler(
        source: FakeCalendarDataSource,
        center: FakeNotificationCenter
    ) throws -> NotificationScheduler {
        let defaults = try #require(
            UserDefaults(suiteName: "CompletedReminderDismissalTests.\(UUID().uuidString)")
        )
        return NotificationScheduler(
            source: source,
            center: center,
            alarmClient: FakeAlarmClient(),
            alarmLedger: AlarmLedger(defaults: defaults),
            settings: NotificationSettings(defaults: defaults),
            styleSettings: NotificationStyleSettings(defaults: defaults),
            capabilities: PlatformCapabilities(platform: .iPhone, areLiveActivitiesSupported: true),
            visibilityStorage: CalendarVisibilityStorage(defaults: defaults),
            planner: NotificationFixtures.planner(),
            clock: { NotificationFixtures.now }
        )
    }

    @Test func replanningDismissesAlertsForRemindersCompletedOrDeletedElsewhere() async throws {
        let open = NotificationFixtures.reminder("open", due: NotificationFixtures.hours(-1))
        let completed = NotificationFixtures.reminder("done", due: NotificationFixtures.hours(-1), isCompleted: true)
        let deleted = NotificationFixtures.reminder("gone", due: NotificationFixtures.hours(-1))
        let source = FakeCalendarDataSource(reminders: [open, completed])
        let center = FakeNotificationCenter()
        center.deliverReminder("open-alert", reference: open.reference)
        center.deliverReminder("done-alert", reference: completed.reference)
        center.deliverReminder("gone-alert", reference: deleted.reference)
        center.deliver("event-alert", endDate: NotificationFixtures.hours(1))
        let scheduler = try makeScheduler(source: source, center: center)

        await scheduler.replan()

        #expect(center.deliveredIdentifiers == ["open-alert", "event-alert"])
    }

    @Test func replanningDismissesAnAlertForAnEarlierOccurrenceOfARecurringReminder() async throws {
        let earlier = NotificationFixtures.reminder("daily", due: NotificationFixtures.hours(-1))
        let advanced = NotificationFixtures.reminder("daily", due: NotificationFixtures.hours(23))
        let source = FakeCalendarDataSource(reminders: [advanced])
        let center = FakeNotificationCenter()
        center.deliverReminder("daily-alert", reference: earlier.reference)
        let scheduler = try makeScheduler(source: source, center: center)

        await scheduler.replan()

        #expect(center.deliveredIdentifiers.isEmpty)
    }

    @Test func replanningKeepsReminderAlertsWithoutReminderAccess() async throws {
        let reminder = NotificationFixtures.reminder("milk", due: NotificationFixtures.hours(-1))
        let source = FakeCalendarDataSource(reminders: [])
        source.setAuthorization(.denied, for: .reminder)
        let center = FakeNotificationCenter()
        center.deliverReminder("milk-alert", reference: reminder.reference)
        let scheduler = try makeScheduler(source: source, center: center)

        await scheduler.replan()

        #expect(center.deliveredIdentifiers == ["milk-alert"])
    }
}
