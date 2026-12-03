import Foundation

public struct AirQualityHour: Sendable, Hashable, Codable {
    public let date: Date
    public let usAQI: Int?
    public let fineParticles: Double?

    public init(date: Date, usAQI: Int?, fineParticles: Double?) {
        self.date = date
        self.usAQI = usAQI
        self.fineParticles = fineParticles
    }
}
