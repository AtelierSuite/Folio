import Foundation

public struct WeatherForecast: Sendable, Hashable {
    public let daily: [DailyWeather]
    public let hourly: [HourlyWeather]

    public init(daily: [DailyWeather], hourly: [HourlyWeather]) {
        self.daily = daily
        self.hourly = hourly
    }
}
