import Foundation

/// Keeps each location's air quality in memory for an hour, so popovers and alerts don't refetch it.
public actor AirQualityRepository {
    private struct Key: Hashable {
        let location: WeatherLocationKey
        let dayStart: Date
    }

    private struct Entry {
        let hours: [AirQualityHour]
        let fetchedAt: Date
    }

    static let lifetime: TimeInterval = 3600

    private let provider: any AirQualityProvider
    private let now: @Sendable () -> Date
    private var entries: [Key: Entry] = [:]

    public init(provider: any AirQualityProvider, now: @escaping @Sendable () -> Date = { .now }) {
        self.provider = provider
        self.now = now
    }

    public func hours(for day: DateInterval, at location: WeatherLocationKey) async -> [AirQualityHour] {
        let key = Key(location: location, dayStart: day.start)
        if let entry = entries[key], now().timeIntervalSince(entry.fetchedAt) < Self.lifetime {
            return entry.hours
        }
        guard let hours = try? await provider.hours(at: location.coordinate, in: day) else {
            return entries[key]?.hours ?? []
        }
        entries[key] = Entry(hours: hours, fetchedAt: now())
        return hours
    }
}
