import Foundation

public struct AirQualityHour: Sendable, Hashable, Codable {
    public let date: Date
    public let usAQI: Int?

    public init(date: Date, usAQI: Int?) {

        self.date = date
        self.usAQI = usAQI
    }
}
