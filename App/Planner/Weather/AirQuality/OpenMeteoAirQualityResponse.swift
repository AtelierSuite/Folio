import Foundation

struct OpenMeteoAirQualityResponse: Decodable {
    let hourly: OpenMeteoAirQualityHourly

    var hours: [AirQualityHour] {
        hourly.time.indices.map { index in
            AirQualityHour(
                date: Date(timeIntervalSince1970: hourly.time[index]),
                usAQI: hourly.usAQI.flatMap { value(at: index, in: $0) }.map { Int($0.rounded()) },
                fineParticles: hourly.fineParticles.flatMap { value(at: index, in: $0) }
            )
        }
    }

    private func value(at index: Int, in values: [Double?]) -> Double? {
        values.indices.contains(index) ? values[index] : nil
    }
}

struct OpenMeteoAirQualityHourly: Decodable {
    let time: [TimeInterval]
    let usAQI: [Double?]?
    let fineParticles: [Double?]?

    enum CodingKeys: String, CodingKey {
        case time
        case usAQI = "us_aqi"
        case fineParticles = "pm2_5"
    }
}
