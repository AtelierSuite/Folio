import Foundation

@MainActor
public protocol RecapHomeMonitoring: AnyObject {
    var authorization: ArrivalAuthorization { get }
    var isMonitoringAvailable: Bool { get }
    var lastKnownCoordinate: PlannerCoordinate? { get }
    var onAuthorizationChange: (@MainActor () -> Void)? { get set }
    func requestAuthorization()
    /// Watches `coordinate` in place of any earlier home, or stops watching when it is `nil`.
    func monitor(_ coordinate: PlannerCoordinate?) async
    func arrivals() -> AsyncStream<Date>
}
