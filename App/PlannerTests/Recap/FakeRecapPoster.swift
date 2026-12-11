import Foundation
import Synchronization
@testable import Planner

final class FakeRecapPoster: RecapNotificationPosting {
    private let pending = Mutex<[String: RecapNotificationRequest]>([:])
    private let delivered = Mutex<Set<String>>([])

    var requests: [RecapNotificationRequest] {
        pending.withLock { Array($0.values).sorted { $0.identifier < $1.identifier } }
    }

    var removedDelivered: Set<String> {
        delivered.withLock { $0 }
    }

    func pendingIdentifiers() async -> [String] {
        pending.withLock { Array($0.keys) }
    }

    func add(_ request: RecapNotificationRequest) async {
        pending.withLock { $0[request.identifier] = request }
    }

    func removePending(_ identifiers: [String]) {
        pending.withLock { pending in
            identifiers.forEach { pending[$0] = nil }
        }
    }

    func removeDelivered(_ identifiers: [String]) {
        delivered.withLock { $0.formUnion(identifiers) }
    }
}

@MainActor
final class FakeHomeMonitor: RecapHomeMonitoring {
    var authorization: ArrivalAuthorization = .always
    var isMonitoringAvailable = true
    var lastKnownCoordinate: PlannerCoordinate?
    var onAuthorizationChange: (@MainActor () -> Void)?
    private(set) var monitoredCoordinate: PlannerCoordinate?
    private(set) var authorizationRequestCount = 0

    func requestAuthorization() {
        authorizationRequestCount += 1
    }

    func monitor(_ coordinate: PlannerCoordinate?) async {
        monitoredCoordinate = coordinate
    }

    func arrivals() -> AsyncStream<Date> {
        AsyncStream { $0.finish() }
    }
}
