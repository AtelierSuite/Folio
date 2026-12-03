import Foundation

public protocol AirQualityProvider: Sendable {
    func hours(at coordinate: PlannerCoordinate, in interval: DateInterval) async throws -> [AirQualityHour]
}
