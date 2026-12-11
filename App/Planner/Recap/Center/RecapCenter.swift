import Foundation
import Observation

/// Sends the evening prompt to review the day: at a set time, or on arriving home with that time as
/// the latest, and at most once a day.
@MainActor
@Observable
public final class RecapCenter {
    public let isArrivalSupported: Bool
    public internal(set) var isEnabled: Bool
    public internal(set) var trigger: RecapTrigger
    public internal(set) var minutes: Int
    public internal(set) var earliestMinutes: Int
    public internal(set) var days: RecapDays
    public internal(set) var place: RecapPlace?
    public internal(set) var authorization: ArrivalAuthorization = .notDetermined
    public internal(set) var reviewedDayKey: String?

    @ObservationIgnored let settings: RecapSettings
    @ObservationIgnored let ledger: RecapLedger
    @ObservationIgnored let loader: RecapLoader
    @ObservationIgnored let poster: any RecapNotificationPosting
    @ObservationIgnored let homeMonitor: (any RecapHomeMonitoring)?
    @ObservationIgnored let workdays: @Sendable () -> Set<Int>
    @ObservationIgnored let calendar: Calendar
    @ObservationIgnored let clock: @Sendable () -> Date
    /// Wraps each arrival, which may have relaunched the app with only a few seconds of background time.
    @ObservationIgnored public var performBackgroundWork: @MainActor (@MainActor () async -> Void) async -> Void
        = { work in await work() }
    @ObservationIgnored var arrivalObservation: Task<Void, Never>?
    @ObservationIgnored private var rescheduleLoop: Task<Void, Never>?
    @ObservationIgnored private var needsReschedule = false

    public init(
        capabilities: PlatformCapabilities,
        makeHomeMonitor: @MainActor () -> any RecapHomeMonitoring = { CoreLocationHomeMonitor() },
        settings: RecapSettings = RecapSettings(),
        ledger: RecapLedger = RecapLedger(),
        loader: RecapLoader = RecapLoader(),
        poster: any RecapNotificationPosting = UserNotificationRecapPoster(),
        workdays: @escaping @Sendable () -> Set<Int> = { WorkWeekStorage().resolvedWorkdays() },
        calendar: Calendar = .autoupdatingCurrent,
        clock: @escaping @Sendable () -> Date = { .now }
    ) {
        isArrivalSupported = capabilities.supports(.geofencedNotifications)
        homeMonitor = isArrivalSupported ? makeHomeMonitor() : nil
        self.settings = settings
        self.ledger = ledger
        self.loader = loader
        self.poster = poster
        self.workdays = workdays
        self.calendar = calendar
        self.clock = clock
        isEnabled = settings.isEnabled
        trigger = isArrivalSupported ? settings.trigger : .time
        minutes = settings.minutes
        earliestMinutes = settings.earliestMinutes
        days = settings.days
        place = settings.place
        reviewedDayKey = ledger.hasReviewed(on: Self.dayKey(for: clock(), in: calendar))
            ? Self.dayKey(for: clock(), in: calendar) : nil
        authorization = homeMonitor?.authorization ?? .notDetermined
        homeMonitor?.onAuthorizationChange = { [weak self] in
            guard let self else { return }
            authorization = homeMonitor?.authorization ?? .notDetermined
            Task { await self.reschedule() }
        }
    }

    public var plan: RecapPlan {
        RecapPlan(
            trigger: trigger,
            minutes: minutes,
            earliestMinutes: earliestMinutes,
            days: days,
            workdays: workdays(),
            calendar: calendar
        )
    }

    public var isMonitoringAvailable: Bool {
        homeMonitor?.isMonitoringAvailable ?? false
    }

    public var lastKnownCoordinate: PlannerCoordinate? {
        homeMonitor?.lastKnownCoordinate
    }

    var isWatchingHome: Bool {
        isEnabled && trigger == .arrival && place != nil && authorization.allowsMonitoring
    }

    /// Whether today's recap is due and hasn't been reviewed yet.
    public func isDueToday(at now: Date = .now) -> Bool {
        isEnabled && plan.isDue(at: now) && reviewedDayKey != Self.dayKey(for: now, in: calendar)
    }

    public func reschedule() async {
        needsReschedule = true
        if let rescheduleLoop {
            await rescheduleLoop.value
            return
        }
        let loop = Task {
            while needsReschedule {
                needsReschedule = false
                await performReschedule()
            }
            rescheduleLoop = nil
        }
        rescheduleLoop = loop
        await loop.value
    }

    static func dayKey(for date: Date, in calendar: Calendar) -> String {
        DailyNoteNaming.dayKey(for: date, timeZone: calendar.timeZone)
    }
}
