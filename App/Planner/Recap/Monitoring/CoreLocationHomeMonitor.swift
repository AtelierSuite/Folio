import CoreLocation
import Foundation
import os

let recapLog = Logger(subsystem: "com.tsubuzaki.Folio", category: "Recap")

/// Watches home with its own `CLMonitor`, apart from Arrival Alerts' regions, so neither replan removes
/// the other's conditions. iOS relaunches Folio on arrival when location is allowed Always.
@MainActor
public final class CoreLocationHomeMonitor: NSObject, RecapHomeMonitoring {
    static let monitorName = "FolioRecapHome"
    static let conditionIdentifier = "folio.recap.home"
    static let radius: CLLocationDistance = 150

    public var onAuthorizationChange: (@MainActor () -> Void)?

    private let manager = CLLocationManager()
    #if !os(watchOS)
    private var monitorTask: Task<CLMonitor, Never>?
    #endif

    override public init() {
        super.init()
        manager.delegate = self
    }

    public var authorization: ArrivalAuthorization {
        ArrivalAuthorization(manager.authorizationStatus)
    }

    public var isMonitoringAvailable: Bool {
        #if os(watchOS)
        false
        #else
        CLLocationManager.isMonitoringAvailable(for: CLCircularRegion.self)
        #endif
    }

    public var lastKnownCoordinate: PlannerCoordinate? {
        manager.location.map {
            PlannerCoordinate(latitude: $0.coordinate.latitude, longitude: $0.coordinate.longitude)
        }
    }

    public func requestAuthorization() {
        switch manager.authorizationStatus {
        case .notDetermined, .authorizedWhenInUse:
            manager.requestAlwaysAuthorization()
        default:
            break
        }
    }

    #if os(watchOS)
    public func monitor(_ coordinate: PlannerCoordinate?) async {}

    public func arrivals() -> AsyncStream<Date> {
        AsyncStream { $0.finish() }
    }
    #else
    public func monitor(_ coordinate: PlannerCoordinate?) async {
        let monitor = await monitor()
        guard let coordinate, isMonitoringAvailable else {
            await monitor.remove(Self.conditionIdentifier)
            return
        }
        let center = CLLocationCoordinate2D(latitude: coordinate.latitude, longitude: coordinate.longitude)
        if let record = await monitor.record(for: Self.conditionIdentifier),
           record.lastEvent.state != .unmonitored,
           let condition = record.condition as? CLMonitor.CircularGeographicCondition,
           condition.center.latitude == center.latitude, condition.center.longitude == center.longitude {
            return
        }
        await monitor.remove(Self.conditionIdentifier)
        await monitor.add(
            CLMonitor.CircularGeographicCondition(center: center, radius: Self.radius),
            identifier: Self.conditionIdentifier
        )
    }

    public func arrivals() -> AsyncStream<Date> {
        AsyncStream { continuation in
            let task = Task {
                let monitor = await monitor()
                do {
                    for try await event in await monitor.events
                    where event.identifier == Self.conditionIdentifier && event.state == .satisfied {
                        continuation.yield(event.date)
                    }
                } catch {
                    recapLog.error("Home arrival events stopped: \(error.localizedDescription)")
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    // Only one CLMonitor with a given name may be open at a time, so every caller shares this one.
    private func monitor() async -> CLMonitor {
        if let monitorTask {
            return await monitorTask.value
        }
        let task = Task { await CLMonitor(Self.monitorName) }
        monitorTask = task
        return await task.value
    }
    #endif
}

extension CoreLocationHomeMonitor: CLLocationManagerDelegate {
    // The manager was made on the main thread, so it calls its delegate there.
    nonisolated public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        MainActor.assumeIsolated { onAuthorizationChange?() }
    }
}
