import Foundation
import Testing
@testable import Planner

struct HumidityAlertTests {
    private func hour(_ date: Date, humidity: Double?, rain: Double = 0) -> HourlyWeather {
        HourlyWeather(
            date: date, symbolName: "cloud", temperatureCelsius: 18,
            precipitationChance: rain, isDaylight: true, humidity: humidity
        )
    }

    @Test func thresholdsAreInclusive() {
        #expect(HumidityAlert(0.7) == .high)
        #expect(HumidityAlert(0.3) == .low)
        #expect(HumidityAlert(0.699) == nil)
        #expect(HumidityAlert(0.301) == nil)
        #expect(HumidityAlert(nil) == nil)
    }

    @Test func fullCoverageFollowsLocalDayLength() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/New_York"))
        for month in [3, 7, 11] {
            let components = DateComponents(year: 2026, month: month, day: month == 3 ? 8 : 1)
            let date = try #require(calendar.date(from: components))
            let day = try #require(calendar.dateInterval(of: .day, for: date))
            let hours = stride(from: day.start, to: day.end, by: 3600).map { hour($0, humidity: 0.8) }
            func alert(_ forecast: [HourlyWeather]) -> HumidityAlert? {
                WeatherDay(dayStart: date, daily: nil, hourly: forecast).allDayHumidity(calendar: calendar)
            }
            #expect(alert(hours) == .high)
            #expect(alert(hours.map { hour($0.date, humidity: 0.2) }) == .low)
            #expect(alert(Array(hours.dropLast())) == nil)
            #expect(alert(Array(hours.dropFirst())) == nil)
            for value in [nil, 0.2, 0.5] {
                var mixed = hours
                mixed[5] = hour(hours[5].date, humidity: value)
                #expect(alert(mixed) == nil)
            }
        }
    }

    @Test func matchingDayAlertOnlySuppressesHumidity() {
        let event = WeatherFixtures.event(
            local: "walk", start: Fixtures.date(2026, 10, 29, hour: 15), coordinate: WeatherFixtures.shibuya
        )
        func highlights(_ header: HumidityAlert?, rain: Double) -> [EventWeatherHighlight] {
            EventWeatherHighlightFinder().highlights(
                for: [event], headerAlert: { _, _ in header },
                hourAt: { _, date in hour(date, humidity: 0.8, rain: rain) }
            )
        }
        #expect(highlights(nil, rain: 0).first?.humidity == 0.8)
        #expect(highlights(.low, rain: 0.6).first?.humidity == 0.8)
        #expect(highlights(.high, rain: 0).isEmpty)
        let rainOnly = highlights(.high, rain: 0.6)
        #expect(rainOnly.first?.humidity == nil)
        #expect(rainOnly.first?.precipitationChance == 0.6)
    }
}
