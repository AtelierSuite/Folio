import Foundation
import Observation

@MainActor
@Observable
public final class NotificationScheduler {
    public internal(set) var authorization: NotificationAuthorization = .notDetermined
    public internal(set) var isEnabled: Bool
    public internal(set) var includesEvents: Bool
    public internal(set) var includesReminders: Bool
    public internal(set) var eventSound: NotificationSound
    public internal(set) var reminderSound: NotificationSound
    public internal(set) var calendarSounds: [String: NotificationSound]
    public internal(set) var alarmAuthorization: NotificationAuthorization = .notDetermined
    public private(set) var lastReport: NotificationReplanReport?
    public internal(set) var needsSoundInstallation = false

    @ObservationIgnored let source: any CalendarDataSource
    @ObservationIgnored let center: any NotificationCenterClient
    @ObservationIgnored let alarmClient: any AlarmSchedulingClient
    @ObservationIgnored let alarmLedger: AlarmLedger
    @ObservationIgnored let settings: NotificationSettings
    @ObservationIgnored let soundSettings: NotificationSoundSettings
    @ObservationIgnored let soundFolder: NotificationSoundFolder?
    @ObservationIgnored public let styleSettings: NotificationStyleSettings
    @ObservationIgnored let allDayAlertTimeSettings: AllDayAlertTimeSettings
    @ObservationIgnored let earlyAlertSettings: ReminderEarlyAlertSettings
    @ObservationIgnored public let capabilities: PlatformCapabilities
    @ObservationIgnored let visibilityStorage: CalendarVisibilityStorage
    @ObservationIgnored let flexTimeStorage: FlexTimeStorage
    @ObservationIgnored let planner: NotificationPlanner
    private static let lookBehind: TimeInterval = 86_400
    private static let lookAhead: TimeInterval = 35 * 86_400
    @ObservationIgnored let clock: @Sendable () -> Date
    @ObservationIgnored private var replanLoop: Task<Void, Never>?
    @ObservationIgnored private var needsReplan = false
    @ObservationIgnored var changeObservation: Task<Void, Never>?
    @ObservationIgnored var debouncedReplan: Task<Void, Never>?
    @ObservationIgnored var periodicReplanning: Task<Void, Never>?
    /// Returns the due dates, by reminder identifier, that an activity alerts for instead of a notification.
    @ObservationIgnored public var reconcileReminderActivities: (@MainActor ([ReminderItem]) async -> [String: Date])?
    @ObservationIgnored public var isAppActive: @MainActor () -> Bool = { false }
    @ObservationIgnored var foregroundAlerts: Task<Void, Never>?
    @ObservationIgnored var awaitedForegroundAlerts: [PlannedNotification] = []
    @ObservationIgnored var postedForegroundAlertIdentifiers: Set<String> = []
    @ObservationIgnored public var didReplan: (@MainActor () async -> Void)?
    @ObservationIgnored var eventImages: (@MainActor ([CalendarEvent]) async -> [CalendarItemReference: URL])?

    public init(
        source: any CalendarDataSource = EventKitDataSource.shared,
        center: (any NotificationCenterClient)? = nil,
        alarmClient: (any AlarmSchedulingClient)? = nil,
        alarmLedger: AlarmLedger = AlarmLedger(),
        settings: NotificationSettings = NotificationSettings(),
        soundSettings: NotificationSoundSettings = NotificationSoundSettings(),
        soundFolder: NotificationSoundFolder? = nil,
        styleSettings: NotificationStyleSettings = .shared,
        allDayAlertTimeSettings: AllDayAlertTimeSettings = .shared,
        earlyAlertSettings: ReminderEarlyAlertSettings = .shared,
        birthdaySettings: BirthdaySettings = .shared,
        capabilities: PlatformCapabilities = .current,
        visibilityStorage: CalendarVisibilityStorage = CalendarVisibilityStorage(),
        flexTimeStorage: FlexTimeStorage = FlexTimeStorage(),
        planner: NotificationPlanner? = nil,
        clock: @escaping @Sendable () -> Date = { .now }
    ) {
        self.source = source
        self.center = center ?? UserNotificationCenterClient(capabilities: capabilities)
        self.alarmClient = alarmClient ?? DefaultAlarmClient.make(capabilities: capabilities)
        self.alarmLedger = alarmLedger
        self.settings = settings
        self.soundSettings = soundSettings
        self.soundFolder = capabilities.supports(.notificationSoundInstallation)
            ? soundFolder ?? NotificationSoundFolder()
            : nil
        self.styleSettings = styleSettings
        self.allDayAlertTimeSettings = allDayAlertTimeSettings
        self.earlyAlertSettings = earlyAlertSettings
        self.capabilities = capabilities
        self.visibilityStorage = visibilityStorage
        self.flexTimeStorage = flexTimeStorage
        let resolver = NotificationStyleResolver(settings: styleSettings, capabilities: capabilities)
        self.planner = planner ?? NotificationPlanner(
            styleResolver: resolver.style(for:),
            allDayAlertMinutes: allDayAlertTimeSettings.minutesAfterMidnight(forCalendar:),
            soundResolver: soundSettings.resolvedSound(for:),
            reminderEarlyAlerts: earlyAlertSettings.alerts(for:),
            birthdayAlarms: { birthdaySettings.defaultAlarms }
        )
        self.clock = clock
        isEnabled = settings.isEnabled
        includesEvents = settings.includesEvents
        includesReminders = settings.includesReminders
        eventSound = soundSettings.sound(for: .event)
        reminderSound = soundSettings.sound(for: .reminder)
        calendarSounds = soundSettings.calendarSounds
    }

    /// With `stopsWhenCancelled`, cancelling the caller stops the replan before the next feature, so a background
    /// refresh that runs out of time ends instead of being killed.
    public func replan(stopsWhenCancelled: Bool = false) async {
        needsReplan = true
        let loop = replanLoop ?? startReplanLoop()
        guard stopsWhenCancelled else {
            await loop.value
            return
        }
        await withTaskCancellationHandler {
            await loop.value
        } onCancel: {
            loop.cancel()
        }
    }

    private func startReplanLoop() -> Task<Void, Never> {
        let loop = Task {
            while needsReplan, !Task.isCancelled {
                needsReplan = false
                await performReplan()
            }
            replanLoop = nil
        }
        replanLoop = loop
        return loop
    }

    private func performReplan() async {
        await refreshSoundFolder()
        authorization = await center.authorization()
        alarmAuthorization = await alarmClient.authorization()
        let pendingIdentifiers = await center.pendingIdentifiers()
        let foreignCount = pendingIdentifiers.count(where: { !NotificationIdentifier.isOwned($0) })
        let budget = planner.budget(pendingIdentifiers: pendingIdentifiers)
        let now = clock()
        await dismissEndedNotifications(at: now)
        await dismissCompletedReminderNotifications()
        let plan: NotificationPlan
        if isEnabled && authorization.allowsScheduling {
            plan = await self.plan(after: now, budget: budget)
        } else {
            plan = .empty
            _ = await reconcileReminderActivities?([])
        }
        scheduleForegroundAlerts(for: plan.interactive)
        let alarms = await replanAlarms(plan.alarms, liveSources: plan.liveAlarmSources)
        let notifications = plan.notifications(adding: alarms.fallbacks, budget: budget)
        let diff = NotificationPlanDiff(
            planned: notifications,
            pendingIdentifiers: pendingIdentifiers.filter { !postedForegroundAlertIdentifiers.contains($0) }
        )
        await center.removePending(withIdentifiers: diff.identifiersToRemove)
        let addedCount = await Self.add(diff.notificationsToAdd, to: center)
        let alarmCount = alarms.count
        let scheduledCount = notifications.count - diff.notificationsToAdd.count + addedCount
        lastReport = NotificationReplanReport(
            date: now,
            budget: budget,
            scheduledCount: scheduledCount,
            pendingCount: foreignCount + scheduledCount,
            addedCount: addedCount,
            removedCount: diff.identifiersToRemove.count,
            alarmCount: alarmCount,
            nextFireDate: plan.nextFireDate
        )
        guard !Task.isCancelled else { return }
        await didReplan?()
    }

    private func plan(after now: Date, budget: Int) async -> NotificationPlan {
        let hiddenCalendars = visibilityStorage.hiddenCalendarIdentifiers
        let hiddenInvitations = visibilityStorage.hiddenInvitationIdentifiers
        let events = includesEvents
            ? await source.flexTimeEvents(
                in: DateInterval(start: now.addingTimeInterval(-Self.lookBehind), end: now.addingTimeInterval(Self.lookAhead)),
                schedule: flexTimeStorage.schedule(),
                calendar: planner.formatter.calendar
            )
            : []
        let reminders = includesReminders
            ? await source.reminders(completedIn: DateInterval(start: now, duration: 0))
            : []
        let visibleEvents = events.filter {
            !hiddenCalendars.contains($0.calendarIdentifier) && !$0.isHiddenInvitation(among: hiddenInvitations)
        }
        let images = await eventImages?(visibleEvents.filter { !$0.alarms.isEmpty }) ?? [:]
        var planner = planner
        if needsSoundInstallation {
            planner.soundResolver = { _ in .system }
        }
        let visibleReminders = reminders.filter { !hiddenCalendars.contains($0.listIdentifier) }
        let resolver = NotificationStyleResolver(settings: styleSettings, capabilities: capabilities)
        let interactiveReminders = visibleReminders.filter { resolver.style(for: $0.reference) == .interactive }
        let interactiveAlerts = await reconcileReminderActivities?(interactiveReminders) ?? [:]
        return planner.plan(
            events: visibleEvents,
            reminders: visibleReminders,
            after: now,
            budget: budget,
            alarmBudget: alarmAuthorization.allowsScheduling ? NotificationPlanner.alarmLimit : nil,
            eventImages: images,
            interactiveAlerts: interactiveAlerts
        )
    }
}
