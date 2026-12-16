import Foundation

public struct EventWeatherHighlightFinder: Sendable {
    public var threshold: Double

    public init(threshold: Double = 0.4) {
        self.threshold = threshold
    }

    public func candidates(in events: [CalendarEvent]) -> [CalendarEvent] {
        events.filter { !$0.isAllDay && $0.coordinate != nil }
    }

    public func highlights(
        for events: [CalendarEvent],
        headerAlert: (PlannerCoordinate, Date) -> HumidityAlert? = { _, _ in nil },
        hourAt: (PlannerCoordinate, Date) -> HourlyWeather?
    ) -> [EventWeatherHighlight] {
        candidates(in: events).compactMap { event in
            guard let coordinate = event.coordinate,
                  let hour = hourAt(coordinate, event.startDate) else { return nil }
            let rain = hour.precipitationChance >= threshold ? hour.precipitationChance : nil
            let alert = HumidityAlert(hour.humidity)
            let humidity = alert != nil && alert != headerAlert(coordinate, event.startDate) ? hour.humidity : nil
            guard rain != nil || humidity != nil else { return nil }
            return EventWeatherHighlight(
                eventID: event.id,
                eventStart: event.startDate,
                eventEnd: event.endDate,
                placeName: event.location.flatMap(Self.placeName),
                precipitationChance: rain,
                humidity: humidity
            )
        }
    }

    static func placeName(from location: String) -> String? {
        let firstLine = location.split(whereSeparator: \.isNewline).first.map(String.init) ?? location
        let trimmed = firstLine.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? nil : trimmed
    }
}
