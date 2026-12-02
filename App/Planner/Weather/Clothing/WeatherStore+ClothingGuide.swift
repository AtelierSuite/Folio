import Foundation

extension WeatherStore {
    /// What to wear on each of `days`, from the last known location so it works from a background task.
    public func clothingGuides(for days: [DateInterval], calendar: Calendar) async -> [Date: ClothingGuide] {
        guard isEnabled, !days.isEmpty, let home = widgetHomeCoordinate ?? fallbackPlace?.coordinate else { return [:] }
        let location = WeatherLocationKey(home)
        let fetched = await repository.days(days, at: location, detail: .dailyAndHourly, calendar: calendar)
        let advisor = ClothingAdvisor(calendar: calendar)
        return fetched.compactMapValues(advisor.guide(for:))
    }
}
