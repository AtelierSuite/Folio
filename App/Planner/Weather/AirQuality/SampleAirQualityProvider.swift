#if DEBUG
import Foundation

public struct SampleAirQualityProvider: AirQualityProvider {
    public init() {}

    public func hours(at coordinate: PlannerCoordinate, in interval: DateInterval) async throws -> [AirQualityHour] {
        stride(from: interval.start, to: interval.end, by: 3600).map { date in
            let day = Int(date.timeIntervalSince1970 / 86400)
            let hour = Int(date.timeIntervalSince1970 / 3600) % 24
            let base = [35, 62, 118, 48, 165, 80, 40][abs(day) % 7]
            let aqi = base + (hour >= 7 && hour <= 9 ? 15 : 0)
            return AirQualityHour(date: date, usAQI: aqi, fineParticles: Double(aqi) * 0.35)
        }
    }
}
#endif
