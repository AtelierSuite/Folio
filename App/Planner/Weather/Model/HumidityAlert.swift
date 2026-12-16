import Foundation

public enum HumidityAlert: Sendable, Hashable {
    case high
    case low

    public init?(_ humidity: Double?) {
        guard let humidity else { return nil }
        if humidity >= 0.7 {
            self = .high
        } else if humidity <= ClothingAdvisor.dryHumidity {
            self = .low
        } else {
            return nil
        }
    }
}

extension WeatherDay {
    public func allDayHumidity(calendar: Calendar) -> HumidityAlert? {
        guard let interval = calendar.dateInterval(of: .day, for: dayStart),
              let alert = HumidityAlert(hourly.first?.humidity) else { return nil }
        var next = interval.start
        for hour in hourly {
            guard hour.date == next, HumidityAlert(hour.humidity) == alert else { return nil }
            next = next.addingTimeInterval(3600)
        }
        return next >= interval.end ? alert : nil
    }
}
