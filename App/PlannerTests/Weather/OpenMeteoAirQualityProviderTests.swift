import Foundation
import Testing
@testable import Planner

struct OpenMeteoAirQualityProviderTests {
    @Test func responseDecodesHoursAndSkipsMissingValues() throws {
        let json = """
        {"hourly":{"time":[1796310000,1796313600],"us_aqi":[42.4,null],"pm2_5":[10.5,null]}}
        """
        let hours = try JSONDecoder().decode(OpenMeteoAirQualityResponse.self, from: Data(json.utf8)).hours
        #expect(hours.map(\.usAQI) == [42, nil])
        #expect(hours.map(\.fineParticles) == [10.5, nil])
        #expect(hours.first?.date == Date(timeIntervalSince1970: 1_796_310_000))
    }

    @Test func requestAsksForTheDayInGMTHours() throws {
        let start = Date(timeIntervalSince1970: 1_796_310_000)
        let url = OpenMeteoAirQualityProvider().requestURL(
            for: WeatherFixtures.tokyo, in: DateInterval(start: start, duration: 86_400)
        )
        let items = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
        let query = Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value ?? "") })
        #expect(query["start_hour"] == "2026-12-03T15:00")
        #expect(query["end_hour"] == "2026-12-04T14:00")
        #expect(query["latitude"] == "35.68")
        #expect(query["hourly"] == "us_aqi,pm2_5")
    }

    @Test(arguments: [
        (30, AirQualityLevel.good), (75, .moderate), (120, .unhealthyForSensitiveGroups),
        (180, .unhealthy), (250, .veryUnhealthy), (400, .hazardous)
    ])
    func usAQIBands(aqi: Int, expected: AirQualityLevel) {
        #expect(AirQualityLevel(usAQI: aqi) == expected)
    }
}
