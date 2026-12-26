import Foundation
@testable import Planner

@MainActor
final class FakeSignificantLocationMonitor: SignificantLocationMonitoring {
    var authorization: ArrivalAuthorization
    var onAuthorizationChange: (@MainActor () -> Void)?
    var onLocationChange: (@MainActor (PlannerCoordinate) -> Void)?
    private(set) var isMonitoring = false
    private(set) var authorizationRequestCount = 0

    init(authorization: ArrivalAuthorization = .always) {
        self.authorization = authorization
    }

    func requestAuthorization() {
        authorizationRequestCount += 1
    }

    func setMonitoring(_ isMonitoring: Bool) {
        self.isMonitoring = isMonitoring
    }
}
