import Foundation
import Testing
@testable import Planner

struct ClothingAdvisorTests {
    private let advisor = ClothingAdvisor(calendar: Fixtures.calendar)
    private let dayStart = Fixtures.date(2026, 12, 3, hour: 0)

    private func day(
        temperatures: [Int: Double], chance: Double = 0, humidity: Double? = nil, daily: DailyWeather? = nil
    ) -> WeatherDay {
        let hourly = temperatures.keys.sorted().map { hour in
            HourlyWeather(
                date: dayStart.addingTimeInterval(TimeInterval(hour) * 3600), symbolName: "sun.max",
                temperatureCelsius: temperatures[hour] ?? 0, precipitationChance: chance, isDaylight: true,
                humidity: humidity
            )
        }
        return WeatherDay(dayStart: dayStart, daily: daily, hourly: hourly)
    }

    private func daily(high: Double, low: Double, chance: Double = 0) -> DailyWeather {
        DailyWeather(
            date: dayStart, symbolName: "cloud", conditionDescription: "Cloudy",
            highCelsius: high, lowCelsius: low, precipitationChance: chance, sunrise: nil, sunset: nil
        )
    }

    @Test(arguments: [
        (30.0, 24.0, ClothingLevel.tShirt),
        (22.0, 17.0, .longSleeves),
        (18.0, 12.0, .layers),
        (12.0, 5.0, .jacket),
        (3.0, -4.0, .winterGear)
    ])
    func levelFollowsTheTypicalTemperature(high: Double, low: Double, expected: ClothingLevel) {
        let guide = advisor.guide(for: day(temperatures: [9: low, 14: high]))
        #expect(guide?.level == expected)
    }

    @Test func nightHoursAreIgnored() {
        let guide = advisor.guide(for: day(temperatures: [3: 2, 9: 24, 14: 28, 23: 5]))
        #expect(guide?.coolestCelsius == 24)
        #expect(guide?.warmestCelsius == 28)
        #expect(guide?.level == .tShirt)
    }

    @Test func dailyHighAndLowAreUsedWithoutHours() {
        let guide = advisor.guide(for: WeatherDay(dayStart: dayStart, daily: daily(high: 19, low: 10), hourly: []))
        #expect(guide?.level == .layers)
        #expect(guide?.swingsWidely == true)
    }

    @Test func likelyRainNeedsAnUmbrella() {
        #expect(advisor.guide(for: day(temperatures: [9: 15, 14: 18], chance: 0.6))?.needsUmbrella == true)
        #expect(advisor.guide(for: day(temperatures: [9: 15, 14: 18], chance: 0.2))?.needsUmbrella == false)
    }

    @Test func aSmallSwingDoesNotSuggestLayers() {
        #expect(advisor.guide(for: day(temperatures: [9: 15, 14: 18]))?.swingsWidely == false)
    }

    @Test func noWeatherGivesNoGuide() {
        #expect(advisor.guide(for: WeatherDay(dayStart: dayStart, daily: nil, hourly: [])) == nil)
    }

    private func airQuality(_ values: [Int: Int]) -> [AirQualityHour] {
        values.map { hour, aqi in
            AirQualityHour(date: dayStart.addingTimeInterval(TimeInterval(hour) * 3600), usAQI: aqi, fineParticles: nil)
        }
    }

    @Test func peakAQIIgnoresNightHoursAndOtherDays() {
        let hours = airQuality([2: 300, 10: 120, 15: 80, 30: 250])
        let guide = advisor.guide(for: day(temperatures: [9: 15, 14: 18]), airQuality: hours)
        #expect(guide?.peakAQI == 120)
        #expect(guide?.mask == .sensitiveAir)
    }

    @Test func unhealthyAirNeedsAMaskBeforeDryAir() {
        let guide = advisor.guide(
            for: day(temperatures: [9: 5, 14: 8], humidity: 0.2), airQuality: airQuality([12: 170])
        )
        #expect(guide?.mask == .unhealthyAir)
    }

    @Test func dryAirSuggestsAMask() {
        #expect(advisor.guide(for: day(temperatures: [9: 5, 14: 8], humidity: 0.25))?.mask == .dryAir)
        #expect(advisor.guide(for: day(temperatures: [9: 5, 14: 8], humidity: 0.55))?.mask == nil)
        #expect(advisor.guide(for: day(temperatures: [9: 5, 14: 8], humidity: 0.25))?.humidity == 0.25)
    }
}
