import Foundation
import Synchronization
import Testing
@testable import Planner

struct AirQualityRepositoryTests {
    private final class FlakyProvider: AirQualityProvider {
        let fails = Mutex(true)

        func hours(at coordinate: PlannerCoordinate, in interval: DateInterval) async throws -> [AirQualityHour] {
            if fails.withLock({ $0 }) { throw URLError(.notConnectedToInternet) }
            return [AirQualityHour(date: interval.start, usAQI: 160, fineParticles: nil)]
        }
    }

    @Test func asksAgainAfterAFailure() async {
        let provider = FlakyProvider()
        let now = Fixtures.date(2026, 10, 29, hour: 9)
        let repository = AirQualityRepository(provider: provider, now: { now })
        let day = DateInterval(start: Fixtures.date(2026, 10, 29), duration: 86_400)
        let location = WeatherLocationKey(WeatherFixtures.tokyo)
        #expect(await repository.hours(for: day, at: location).isEmpty)
        provider.fails.withLock { $0 = false }
        #expect(await repository.hours(for: day, at: location).map(\.usAQI) == [160])
        provider.fails.withLock { $0 = true }
        #expect(await repository.hours(for: day, at: location).count == 1)
    }
}
