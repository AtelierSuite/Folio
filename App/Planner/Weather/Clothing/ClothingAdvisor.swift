import Foundation

public struct ClothingAdvisor: Sendable {
    static let wideSwingCelsius: Double = 8
    static let umbrellaChance = 0.5
    static let dryHumidity = 0.3
    public static let outdoorHours = 7..<21

    private let calendar: Calendar

    public init(calendar: Calendar) {
        self.calendar = calendar
    }

    public func guide(for day: WeatherDay, airQuality: [AirQualityHour] = []) -> ClothingGuide? {
        let outdoorHours = day.hourly.filter { isOutdoorHour($0.date) }
        let temperatures = outdoorHours.map(\.temperatureCelsius)
        let coolest: Double
        let warmest: Double
        let rainChance: Double
        if let low = temperatures.min(), let high = temperatures.max() {
            coolest = low
            warmest = high
            rainChance = max(outdoorHours.map(\.precipitationChance).max() ?? 0, day.daily?.precipitationChance ?? 0)
        } else if let daily = day.daily {
            coolest = daily.lowCelsius
            warmest = daily.highCelsius
            rainChance = daily.precipitationChance
        } else {
            return nil
        }
        return ClothingGuide(
            level: .level(forTypicalCelsius: (coolest + warmest) / 2),
            coolestCelsius: coolest,
            warmestCelsius: warmest,
            needsUmbrella: rainChance >= Self.umbrellaChance,
            humidity: averageHumidity(of: outdoorHours),
            peakAQI: airQuality
                .filter { isOutdoorHour($0.date) && calendar.isDate($0.date, inSameDayAs: day.dayStart) }
                .compactMap(\.usAQI)
                .max()
        )
    }

    private func isOutdoorHour(_ date: Date) -> Bool {
        Self.outdoorHours.contains(calendar.component(.hour, from: date))
    }

    private func averageHumidity(of hours: [HourlyWeather]) -> Double? {
        let values = hours.compactMap(\.humidity)
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +) / Double(values.count)
    }
}
