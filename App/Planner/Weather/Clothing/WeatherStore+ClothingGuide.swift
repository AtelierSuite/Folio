import Foundation

extension WeatherStore {
    /// What to wear on each of `days`, from the last known location so it works from a background task.
    public func clothingGuides(for days: [DateInterval], calendar: Calendar) async -> [Date: ClothingGuide] {
        guard isEnabled, !days.isEmpty, let home = widgetHomeCoordinate ?? fallbackPlace?.coordinate else { return [:] }
        let location = WeatherLocationKey(home)
        let fetched = await repository.days(days, at: location, detail: .dailyAndHourly, calendar: calendar)
        let advisor = ClothingAdvisor(calendar: calendar)
        var guides: [Date: ClothingGuide] = [:]
        for day in days {
            guard let weather = fetched[day.start] else { continue }
            let hours = await airQualityHours(for: day, at: location)
            guides[day.start] = advisor.guide(for: weather, airQuality: hours)
        }
        return guides
    }

    /// What to wear on one day the app already shows weather for, with air quality near home.
    public func clothingGuide(for weather: WeatherDay, calendar: Calendar) async -> ClothingGuide? {
        let advisor = ClothingAdvisor(calendar: calendar)
        guard let day = calendar.dateInterval(of: .day, for: weather.dayStart),
              let home = await nearbyCoordinate() else { return advisor.guide(for: weather) }
        let hours = await airQualityHours(for: day, at: WeatherLocationKey(home))
        return advisor.guide(for: weather, airQuality: hours)
    }

    private func nearbyCoordinate() async -> PlannerCoordinate? {
        if let known = widgetHomeCoordinate { return known }
        return await homeCoordinate()
    }

    private func airQualityHours(for day: DateInterval, at location: WeatherLocationKey) async -> [AirQualityHour] {
        guard showsAirQuality, let airQuality else { return [] }
        return await airQuality.hours(for: day, at: location)
    }
}
