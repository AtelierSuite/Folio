import Foundation
import Testing
import UserNotifications
@testable import Planner

@MainActor
struct InteractiveReminderTests {
    private let defaults: UserDefaults
    private let styleSettings: NotificationStyleSettings
    private let center = FakeNotificationCenter()
    private let first = NotificationFixtures.reminder("first", due: NotificationFixtures.hours(1))
    private let second = NotificationFixtures.reminder("second", due: NotificationFixtures.hours(1.25))

    init() throws {
        defaults = try #require(UserDefaults(suiteName: "InteractiveReminderTests.\(UUID().uuidString)"))
        styleSettings = NotificationStyleSettings(defaults: defaults)
        styleSettings.setDefaultStyle(.interactive, forCalendar: first.listIdentifier)
    }

    private func makeScheduler(source: FakeCalendarDataSource) -> NotificationScheduler {
        let settings = NotificationSettings(defaults: defaults)
        settings.isEnabled = true
        let capabilities = PlatformCapabilities(platform: .iPhone, areLiveActivitiesSupported: true)
        let resolver = NotificationStyleResolver(settings: styleSettings, capabilities: capabilities)
        var planner = NotificationFixtures.planner()
        planner.styleResolver = resolver.style(for:)
        return NotificationScheduler(
            source: source,
            center: center,
            alarmClient: FakeAlarmClient(),
            alarmLedger: AlarmLedger(defaults: defaults),
            settings: settings,
            styleSettings: styleSettings,
            capabilities: capabilities,
            visibilityStorage: CalendarVisibilityStorage(defaults: defaults),
            planner: planner,
            clock: { NotificationFixtures.now }
        )
    }

    @Test func onlyVisibleInteractiveRemindersAreGrouped() async throws {
        CalendarVisibilityStorage(defaults: defaults).hiddenCalendarIdentifiers = ["hidden"]
        styleSettings.setDefaultStyle(.interactive, forCalendar: "hidden")
        let hidden = NotificationFixtures.reminder("hidden", due: first.dueDate, listIdentifier: "hidden")
        let ordinary = NotificationFixtures.reminder("ordinary", due: first.dueDate, listIdentifier: "ordinary")
        let scheduler = makeScheduler(
            source: FakeCalendarDataSource(reminders: [first, hidden, second, ordinary])
        )
        var received: [String] = []
        scheduler.reconcileReminderActivities = { reminders in
            received = reminders.map(\.id).sorted()
            return [:]
        }
        await scheduler.replan()
        #expect(received == ["first", "second"])
        await scheduler.setIncludesReminders(false)
        #expect(received.isEmpty)
    }

    @Test func activityReplacesOnlyTheNotificationsItAlertsFor() async throws {
        let scheduler = makeScheduler(source: FakeCalendarDataSource(reminders: [first, second]))
        scheduler.reconcileReminderActivities = { reminders in
            ReminderActivityPlan(reminders: reminders, now: NotificationFixtures.now, activeStarts: [])
                .groups.first?.alertedDueDates ?? [:]
        }
        await scheduler.replan()
        #expect(center.pendingNotifications.map(\.content.title) == ["second"])
    }

    @Test func remindersKeepNotificationsWhenNoActivityCouldBeScheduled() async throws {
        let scheduler = makeScheduler(source: FakeCalendarDataSource(reminders: [first, second]))
        scheduler.reconcileReminderActivities = { _ in [:] }
        await scheduler.replan()
        #expect(center.pendingNotifications.map(\.content.title) == ["first", "second"])
    }

    @Test func bannerOnlyAlertIsSilentUntilItIsSnoozed() async throws {
        let planned = try #require(
            NotificationFixtures.planner().plan(
                events: [], reminders: [first], after: NotificationFixtures.now, budget: 1
            ).first
        )
        let content = UNNotificationContent.make(
            PlannedNotification(planned.candidate, style: .interactive, sound: .system, isBannerOnly: true)
        )
        #expect(content.sound == nil)
        #expect(NotificationUserInfo.isBannerOnly(content.userInfo))

        let snoozed = content.restoredForSnooze()
        #expect(snoozed.sound != nil)
        #expect(!NotificationUserInfo.isBannerOnly(snoozed.userInfo))
        #expect(snoozed.interruptionLevel == .timeSensitive)
    }

    @Test func turningNotificationsOffEndsActivities() async throws {
        let scheduler = makeScheduler(source: FakeCalendarDataSource(reminders: [first]))
        var received: [ReminderItem]?
        scheduler.reconcileReminderActivities = { reminders in
            received = reminders
            return [:]
        }
        await scheduler.setEnabled(false)
        #expect(received?.isEmpty == true)
    }

    @Test(arguments: [true, false])
    func dueAlertIsPostedOnlyWhileFolioIsOnScreen(isActive: Bool) async throws {
        let due = NotificationFixtures.reminder("due", due: NotificationFixtures.now.addingTimeInterval(1))
        let scheduler = makeScheduler(source: FakeCalendarDataSource(reminders: [due]))
        scheduler.isAppActive = { isActive }
        scheduler.reconcileReminderActivities = { reminders in
            ReminderActivityPlan(reminders: reminders, now: NotificationFixtures.now, activeStarts: [])
                .groups.first?.alertedDueDates ?? [:]
        }
        await scheduler.replan()
        await scheduler.foregroundAlerts?.value
        #expect(center.pendingNotifications.map(\.content.title) == (isActive ? ["due"] : []))
        #expect(center.pendingNotifications.allSatisfy { $0.isBannerOnly })

        scheduler.reconcileReminderActivities = { _ in [:] }
        await scheduler.setIncludesReminders(false)
        #expect(center.pendingNotifications.count == (isActive ? 1 : 0))
    }
}
