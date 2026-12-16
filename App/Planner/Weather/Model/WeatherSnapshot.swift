import Foundation

/// The weather for the days a view shows, keyed by the start of each day.
public struct WeatherSnapshot: Sendable, Hashable {
    public let days: [Date: WeatherDay]
    public let eventHighlights: [EventWeatherHighlight]
    public let allDayHumidity: [Date: HumidityAlert]
    public let attribution: WeatherAttribution?

    public static let empty = WeatherSnapshot(
        days: [:], eventHighlights: [], allDayHumidity: [:], attribution: nil
    )

    public var hasWeather: Bool {
        days.values.contains { $0.daily != nil || !$0.hourly.isEmpty }
    }

    public func day(startingAt dayStart: Date) -> WeatherDay? {
        days[dayStart]
    }
}
