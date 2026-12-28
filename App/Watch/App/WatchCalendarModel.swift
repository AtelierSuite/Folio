import Observation
import Planner
import WidgetKit

@MainActor
@Observable
final class WatchCalendarModel {
    static func displayTime(_ date: Date) -> Date {
        #if DEBUG && ATELIER_SCREENSHOTS
        let components = DateComponents(year: 2026, month: 4, day: 6, hour: 10, minute: 30)
        return Calendar.current.date(from: components) ?? date
        #else
        date
        #endif
    }

    #if DEBUG && ATELIER_SCREENSHOTS
    let authorization = CalendarAuthorizationStatus.fullAccess
    let revision = 0
    let canReadEvents = true

    func requestAccess() async {}
    func refreshAuthorization() {}

    func events(for request: WidgetSnapshotRequest, at now: Date) async -> [CalendarEvent] {
        guard let interval = request.eventInterval else { return [] }
        return WatchScreenshotEvents.events(in: interval, anchor: Self.displayTime(now))
    }
    #else
    private(set) var authorization: CalendarAuthorizationStatus
    /// Goes up whenever the calendars change, so views reload their events.
    private(set) var revision = 0

    @ObservationIgnored private let source: any CalendarDataSource
    @ObservationIgnored private let loader: WidgetSnapshotLoader
    @ObservationIgnored private var changeObservation: Task<Void, Never>?

    init(source: any CalendarDataSource = EventKitDataSource.shared) {
        self.source = source
        loader = WidgetSnapshotLoader(source: source)
        authorization = source.authorizationStatus(for: .event)
        #if DEBUG
        if WatchSampleEvents.isEnabled {
            authorization = .fullAccess
        }
        #endif
        observeChanges()
    }

    var canReadEvents: Bool {
        authorization.allowsReading
    }

    func requestAccess() async {
        _ = try? await source.requestFullAccess(to: .event)
        refreshAuthorization()
    }

    func refreshAuthorization() {
        let status = source.authorizationStatus(for: .event)
        guard status != authorization, !isShowingSamples else { return }
        authorization = status
        calendarsDidChange()
    }

    func events(for request: WidgetSnapshotRequest, at now: Date) async -> [CalendarEvent] {
        #if DEBUG
        if WatchSampleEvents.isEnabled, let interval = request.eventInterval {
            return WatchSampleEvents.events(in: interval)
        }
        #endif
        return await loader.load(request, at: now).events
    }

    private var isShowingSamples: Bool {
        #if DEBUG
        WatchSampleEvents.isEnabled
        #else
        false
        #endif
    }

    private func observeChanges() {
        let changes = source.changes()
        changeObservation = Task { [weak self] in
            for await _ in changes {
                self?.calendarsDidChange()
            }
        }
    }

    private func calendarsDidChange() {
        revision += 1
        WidgetCenter.shared.reloadAllTimelines()
    }
    #endif
}
