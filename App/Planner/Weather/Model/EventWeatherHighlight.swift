import Foundation

public struct EventWeatherHighlight: Sendable, Hashable, Identifiable {
    public let eventID: String
    public let eventStart: Date
    public let eventEnd: Date
    public let placeName: String?
    public let precipitationChance: Double?
    public let humidity: Double?

    public var id: String { eventID }
}
