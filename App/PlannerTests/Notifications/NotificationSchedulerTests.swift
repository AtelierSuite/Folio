import Foundation
import Testing
@testable import Planner

@MainActor
struct NotificationSchedulerTests {
    private func makeDefaults() throws -> UserDefaults {
        try #require(UserDefaults(suiteName: "NotificationSchedulerTests.\(UUID().uuidString)"))
    }

    private func makeScheduler(
        source: FakeCalendarDataSource,
        center: FakeNotificationCenter,
        defaults: UserDefaults,
        isEnabled: Bool = true
    ) -> NotificationScheduler {
        let settings = NotificationSettings(defaults: defaults)
        settings.isEnabled = isEnabled
        return NotificationScheduler(
            source: source,
            center: center,
            alarmClient: FakeAlarmClient(),
            alarmLedger: AlarmLedger(defaults: defaults),
            settings: settings,
            styleSettings: NotificationStyleSettings(defaults: defaults),
            capabilities: PlatformCapabilities(platform: .iPhone, areLiveActivitiesSupported: true),
            visibilityStorage: CalendarVisibilityStorage(defaults: defaults),
            planner: NotificationFixtures.planner(),
            clock: { NotificationFixtures.now }
        )
    }

    private func events(_ count: Int, prefix: String = "event") -> [CalendarEvent] {
        (0..<count).map { index in
            NotificationFixtures.event("\(prefix)-\(index)", start: NotificationFixtures.hours(Double(index) + 1))
        }
    }

    @Test func reminderActivitiesRespectVisibilityAndKeepAlertsSeparate() async throws {
        let defaults = try makeDefaults()
        CalendarVisibilityStorage(defaults: defaults).hiddenCalendarIdentifiers = ["hidden"]
        let first = NotificationFixtures.reminder("first", due: NotificationFixtures.hours(1))
        let second = NotificationFixtures.reminder("second", due: NotificationFixtures.hours(1.25))
        let hidden = NotificationFixtures.reminder("hidden", due: first.dueDate, listIdentifier: "hidden")
        let source = FakeCalendarDataSource(reminders: [first, hidden, second])
        let center = FakeNotificationCenter()
        let scheduler = makeScheduler(source: source, center: center, defaults: defaults)
        var groups: [ReminderActivityPlan.Group] = []
        scheduler.reconcileReminderActivities = { reminders in
            groups = ReminderActivityPlan(reminders: reminders, now: NotificationFixtures.now, activeStarts: []).groups
        }
        await scheduler.replan()
        #expect(groups.count == 1)
        #expect(groups.first?.entries.map(\.id) == ["first", "second"])
        #expect(center.pendingNotifications.map(\.fireDate).sorted() == [first, second].compactMap(\.dueDate))
        source.replaceReminders([second])
        await scheduler.replan()
        #expect(groups.first?.start == second.dueDate)
        #expect(center.pendingNotifications.map(\.fireDate) == [second].compactMap(\.dueDate))
        await scheduler.setIncludesReminders(false)
        #expect(groups.isEmpty)
        #expect(center.pendingCount == 0)
    }

    @Test func disabledSchedulerSchedulesNothingAndNeverAsksForPermission() async throws {
        let center = FakeNotificationCenter(authorization: .notDetermined)
        let scheduler = makeScheduler(
            source: FakeCalendarDataSource(events: events(5)),
            center: center,
            defaults: try makeDefaults(),
            isEnabled: false
        )
        await scheduler.replan()
        #expect(center.pendingCount == 0)
        #expect(center.authorizationRequestCount == 0)
        #expect(scheduler.lastReport?.scheduledCount == 0)
    }

    @Test func enablingRequestsPermissionOnceThenSchedules() async throws {
        let center = FakeNotificationCenter(authorization: .notDetermined)
        let defaults = try makeDefaults()
        let scheduler = makeScheduler(
            source: FakeCalendarDataSource(events: events(3)), center: center, defaults: defaults, isEnabled: false
        )
        #expect(await scheduler.setEnabled(true))
        #expect(center.authorizationRequestCount == 1)
        #expect(center.pendingCount == 3)
        #expect(NotificationSettings(defaults: defaults).isEnabled)

        await scheduler.setEnabled(false)
        #expect(center.pendingCount == 0)
        await scheduler.setEnabled(true)
        #expect(center.authorizationRequestCount == 1)
    }

    @Test func deniedPermissionLeavesNotificationsOff() async throws {
        let center = FakeNotificationCenter(authorization: .notDetermined)
        center.setAuthorization(.notDetermined, afterRequest: .denied)
        let defaults = try makeDefaults()
        let scheduler = makeScheduler(
            source: FakeCalendarDataSource(events: events(3)), center: center, defaults: defaults, isEnabled: false
        )
        #expect(await scheduler.setEnabled(true) == false)
        #expect(!scheduler.isEnabled)
        #expect(scheduler.authorization == .denied)
        #expect(center.pendingCount == 0)
        #expect(!NotificationSettings(defaults: defaults).isEnabled)
    }

    @Test func hundredsOfItemsNeverExceedTheLimit() async throws {
        let reminders = (0..<200).map { index in
            NotificationFixtures.reminder("reminder-\(index)", due: NotificationFixtures.hours(Double(index) + 0.5))
        }
        let center = FakeNotificationCenter()
        let scheduler = makeScheduler(
            source: FakeCalendarDataSource(events: events(400), reminders: reminders),
            center: center,
            defaults: try makeDefaults()
        )
        await scheduler.replan()
        #expect(center.pendingCount == 40)
        #expect(center.maximumPendingCount <= 64)
        #expect(center.pendingNotifications.first?.content.title == "reminder-0")
        #expect(scheduler.lastReport?.nextFireDate == NotificationFixtures.hours(0.5))
    }

    @Test func foreignRequestsShrinkTheBudgetSoTheTotalStaysWithinTheLimit() async throws {
        let foreign = (0..<10).map { "folio.snooze.\($0)" }
        let center = FakeNotificationCenter(foreignIdentifiers: foreign)
        let scheduler = makeScheduler(
            source: FakeCalendarDataSource(events: events(200)), center: center, defaults: try makeDefaults()
        )
        await scheduler.replan()
        #expect(center.pendingCount == 44)
        #expect(center.pendingNotifications.count == 34)
        #expect(center.maximumPendingCount == 44)
        #expect(scheduler.lastReport?.pendingCount == 44)
    }

    @Test func pendingMedicationRemindersAreNotCountedTwice() async throws {
        let medications = (0..<MedicationReminder.limit).map { "\(MedicationReminder.identifierPrefix)\($0)" }
        let center = FakeNotificationCenter(foreignIdentifiers: medications)
        let scheduler = makeScheduler(
            source: FakeCalendarDataSource(events: events(200)), center: center, defaults: try makeDefaults()
        )
        await scheduler.replan()
        #expect(center.pendingNotifications.count == 40)
        #expect(center.pendingCount + LeaveAlert.notificationLimit + NotificationPlanner.defaultReservedSlots <= 64)
    }

    @Test func replanningAppliesOnlyTheDiff() async throws {
        let source = FakeCalendarDataSource(events: events(10))
        let center = FakeNotificationCenter()
        let scheduler = makeScheduler(source: source, center: center, defaults: try makeDefaults())
        await scheduler.replan()
        #expect(center.addCount == 10)

        await scheduler.replan()
        #expect(center.addCount == 10)
        #expect(center.removeCount == 0)

        var changed = events(10)
        changed[3] = NotificationFixtures.event("event-3", start: NotificationFixtures.hours(30))
        changed.remove(at: 7)
        source.replaceEvents(changed)
        await scheduler.replan()
        #expect(center.addCount == 11)
        #expect(center.removeCount == 2)
        #expect(center.pendingNotifications.map(\.content.title).last == "event-3")
        #expect(!center.pendingNotifications.map(\.content.title).contains("event-7"))
    }

    @Test func revokedPermissionClearsOwnRequestsOnly() async throws {
        let center = FakeNotificationCenter(foreignIdentifiers: ["other"])
        let scheduler = makeScheduler(
            source: FakeCalendarDataSource(events: events(5)), center: center, defaults: try makeDefaults()
        )
        await scheduler.replan()
        #expect(center.pendingCount == 6)
        center.setAuthorization(.denied, afterRequest: .denied)
        await scheduler.replan()
        #expect(center.pendingCount == 1)
        #expect(scheduler.authorization == .denied)
    }

    @Test func respectsHiddenCalendarsAndItemKindSwitches() async throws {
        let defaults = try makeDefaults()
        CalendarVisibilityStorage(defaults: defaults).hiddenCalendarIdentifiers = ["hidden"]
        let source = FakeCalendarDataSource(
            events: [
                NotificationFixtures.event("visible", start: NotificationFixtures.hours(1)),
                NotificationFixtures.event("secret", start: NotificationFixtures.hours(2), calendarIdentifier: "hidden")
            ],
            reminders: [NotificationFixtures.reminder("task", due: NotificationFixtures.hours(3))]
        )
        let center = FakeNotificationCenter()
        let scheduler = makeScheduler(source: source, center: center, defaults: defaults)
        await scheduler.replan()
        #expect(center.pendingNotifications.map(\.content.title) == ["visible", "task"])

        await scheduler.setIncludesReminders(false)
        #expect(center.pendingNotifications.map(\.content.title) == ["visible"])
        await scheduler.setIncludesEvents(false)
        #expect(center.pendingCount == 0)
        #expect(!NotificationSettings(defaults: defaults).includesEvents)
    }

    @Test func hiddenInvitationsRaiseNoAlerts() async throws {
        let defaults = try makeDefaults()
        let invitation = InvitationFixtures.invitation(
            local: "resent", start: NotificationFixtures.hours(2),
            alarms: [.relative(offset: -600)], userStatus: .pending
        )
        CalendarVisibilityStorage(defaults: defaults).hiddenInvitationIdentifiers = [invitation.invitationIdentifier]
        let source = FakeCalendarDataSource(
            events: [NotificationFixtures.event("visible", start: NotificationFixtures.hours(1)), invitation]
        )
        let center = FakeNotificationCenter()
        await makeScheduler(source: source, center: center, defaults: defaults).replan()
        #expect(center.pendingNotifications.map(\.content.title) == ["visible"])
    }

    @Test func calendarChangesTriggerAReplan() async throws {
        let source = FakeCalendarDataSource(events: events(2))
        let center = FakeNotificationCenter()
        let scheduler = makeScheduler(source: source, center: center, defaults: try makeDefaults())
        scheduler.startObservingChanges(debounce: .zero)
        defer { scheduler.stopObservingChanges() }
        await scheduler.replan()
        #expect(center.pendingCount == 2)

        source.replaceEvents(events(5))
        source.postChange()
        let deadline = ContinuousClock.now + .seconds(5)
        while center.pendingCount != 5, ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(center.pendingCount == 5)
    }

    @Test func overlappingReplansConvergeOnTheLatestState() async throws {
        let source = FakeCalendarDataSource(events: events(3))
        let center = FakeNotificationCenter()
        let scheduler = makeScheduler(source: source, center: center, defaults: try makeDefaults())
        async let first: Void = scheduler.replan()
        source.replaceEvents(events(8, prefix: "moved"))
        async let second: Void = scheduler.replan()
        async let third: Void = scheduler.replan()
        _ = await (first, second, third)
        #expect(center.pendingNotifications.map(\.content.title) == (0..<8).map { "moved-\($0)" })
        #expect(center.maximumPendingCount <= 64)
    }
}

extension NotificationSchedulerTests {
    @Test func flexTimeDelaysAlertsOfTheDaysEvents() async throws {
        let defaults = try makeDefaults()
        let storage = FlexTimeStorage(defaults: defaults)
        storage.setDelay(3 * 3600, on: HolidayDay(date: NotificationFixtures.now, timeZone: Fixtures.calendar.timeZone))
        let settings = NotificationSettings(defaults: defaults)
        settings.isEnabled = true
        let center = FakeNotificationCenter(authorization: .authorized)
        let scheduler = NotificationScheduler(
            source: FakeCalendarDataSource(events: [
                NotificationFixtures.event("missed", start: NotificationFixtures.hours(-1)),
                NotificationFixtures.event("tomorrow", start: NotificationFixtures.hours(24))
            ]),
            center: center,
            alarmClient: FakeAlarmClient(),
            alarmLedger: AlarmLedger(defaults: defaults),
            settings: settings,
            styleSettings: NotificationStyleSettings(defaults: defaults),
            capabilities: PlatformCapabilities(platform: .iPhone, areLiveActivitiesSupported: true),
            visibilityStorage: CalendarVisibilityStorage(defaults: defaults),
            flexTimeStorage: storage,
            planner: NotificationFixtures.planner(),
            clock: { NotificationFixtures.now }
        )
        await scheduler.replan()
        #expect(center.pendingNotifications.map(\.fireDate).sorted() == [
            NotificationFixtures.hours(2).addingTimeInterval(-600),
            NotificationFixtures.hours(24).addingTimeInterval(-600)
        ])
    }
}
