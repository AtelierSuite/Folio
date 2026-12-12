import Foundation
import Testing
@testable import Planner

@MainActor
struct RecapCenterTests {
    private let home = RecapPlace(name: "Home", coordinate: PlannerCoordinate(latitude: 35.68, longitude: 139.76))
    private let poster = FakeRecapPoster()
    private let monitor = FakeHomeMonitor()
    private let clock = MovableClock(Fixtures.date(2026, 10, 29, hour: 8))
    private let reminder = Fixtures.reminder(local: "Pay rent", due: Fixtures.date(2026, 10, 29, hour: 17))

    private func center(reminders: [ReminderItem]? = nil) throws -> RecapCenter {
        let defaults = try #require(UserDefaults(suiteName: "RecapCenterTests.\(UUID().uuidString)"))
        let focusStorage = FocusFilterStorage(defaults: defaults)
        let source = FakeCalendarDataSource(reminders: reminders ?? [reminder])
        let monitor = monitor
        let clock = clock
        return RecapCenter(
            capabilities: PlatformCapabilities(platform: .iPhone, areLiveActivitiesSupported: true),
            makeHomeMonitor: { monitor },
            settings: RecapSettings(defaults: defaults),
            ledger: RecapLedger(defaults: defaults),
            loader: RecapLoader(
                source: source,
                visibilityStorage: try IntentTestSupport.visibilityStorage(),
                focusFilterStorage: focusStorage,
                calendar: Fixtures.calendar
            ),
            poster: poster,
            workdays: { [2, 3, 4, 5, 6] },
            calendar: Fixtures.calendar,
            clock: { clock.now }
        )
    }

    private func arrivalCenter() async throws -> RecapCenter {
        let center = try center()
        await center.setPlace(home)
        await center.setTrigger(.arrival)
        await center.setEnabled(true)
        return center
    }

    @Test func schedulesTodayAndTomorrowAtTheChosenTime() async throws {
        let center = try center()

        await center.setEnabled(true)

        #expect(poster.requests.map(\.identifier) == ["folio.recap.time.2026-10-29", "folio.recap.time.2026-10-30"])
        #expect(poster.requests.first?.trigger == .date(Fixtures.date(2026, 10, 29, hour: 21)))
    }

    @Test func skipsQuietDays() async throws {
        let center = try center(reminders: [])

        await center.setEnabled(true)

        #expect(poster.requests.isEmpty)
    }

    @Test func turningOffClearsEverything() async throws {
        let center = try await arrivalCenter()

        await center.setEnabled(false)

        #expect(poster.requests.isEmpty)
        #expect(monitor.monitoredCoordinate == nil)
    }

    @Test func watchesHomeOnlyWhenWaitingForAnArrival() async throws {
        let center = try await arrivalCenter()
        #expect(monitor.monitoredCoordinate == home.coordinate)

        await center.setTrigger(.time)

        #expect(monitor.monitoredCoordinate == nil)
    }

    @Test func arrivingHomeReplacesTheFallbackOnce() async throws {
        let center = try await arrivalCenter()
        clock.move(to: Fixtures.date(2026, 10, 29, hour: 18))

        await center.handleArrival(at: clock.now)
        await center.handleArrival(at: clock.now)

        #expect(poster.requests.map(\.identifier) == ["folio.recap.home.2026-10-29", "folio.recap.time.2026-10-30"])
        #expect(poster.requests.first?.trigger == .delay(RecapPlan.arrivalDelay))

        await center.reschedule()

        #expect(!poster.requests.map(\.identifier).contains("folio.recap.time.2026-10-29"))
    }

    @Test func ignoresArrivalsOutsideTheWindowOrFromLongAgo() async throws {
        let center = try await arrivalCenter()
        clock.move(to: Fixtures.date(2026, 10, 29, hour: 12))
        await center.handleArrival(at: clock.now)
        clock.move(to: Fixtures.date(2026, 10, 29, hour: 19))
        await center.handleArrival(at: Fixtures.date(2026, 10, 29, hour: 17))

        #expect(poster.requests.map(\.identifier) == ["folio.recap.time.2026-10-29", "folio.recap.time.2026-10-30"])
    }

    @Test func reviewingTheDayClearsItsPrompts() async throws {
        let center = try center()
        await center.setEnabled(true)
        clock.move(to: Fixtures.date(2026, 10, 29, hour: 19))
        #expect(center.isDueToday(at: Fixtures.date(2026, 10, 29, hour: 21)))

        center.markReviewed(clock.now)
        await center.reschedule()

        #expect(poster.requests.map(\.identifier) == ["folio.recap.time.2026-10-30"])
        #expect(poster.removedDelivered.contains("folio.recap.time.2026-10-29"))
        #expect(!center.isDueToday(at: Fixtures.date(2026, 10, 29, hour: 21)))
    }

    @Test func reviewingAnEarlierDayKeepsTodayReviewed() async throws {
        let center = try center()
        await center.setEnabled(true)
        clock.move(to: Fixtures.date(2026, 10, 29, hour: 22))

        center.markReviewed(clock.now)
        center.markReviewed(Fixtures.date(2026, 10, 28, hour: 12))
        await center.reschedule()

        #expect(!center.isDueToday(at: clock.now))
        #expect(poster.removedDelivered.contains("folio.recap.time.2026-10-28"))
    }

    @Test func remindLaterSendsTheDayAgainInAnHour() async throws {
        let center = try center()

        await center.remindLater(dayKey: "2026-10-29")

        #expect(poster.requests.map(\.trigger) == [.delay(RecapNotification.laterDelay)])
    }
}
