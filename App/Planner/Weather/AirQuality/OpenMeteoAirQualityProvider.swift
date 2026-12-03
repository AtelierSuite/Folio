import Foundation

/// Open-Meteo's air quality forecast (Copernicus CAMS), credited with `OpenMeteoAirQualityProvider.attributionURL`.
public struct OpenMeteoAirQualityProvider: AirQualityProvider {
    public static let attributionURL = URL(string: "https://open-meteo.com/")!
    private static let endpoint = URL(string: "https://air-quality-api.open-meteo.com/v1/air-quality")!

    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func hours(at coordinate: PlannerCoordinate, in interval: DateInterval) async throws -> [AirQualityHour] {
        let (data, response) = try await session.data(from: requestURL(for: coordinate, in: interval))
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode(OpenMeteoAirQualityResponse.self, from: data).hours
    }

    func requestURL(for coordinate: PlannerCoordinate, in interval: DateInterval) -> URL {
        let hourFormat = Date.ISO8601FormatStyle(timeZone: .gmt).year().month().day().dateTimeSeparator(.standard)
            .time(includingFractionalSeconds: false)
        func hour(_ date: Date) -> String {
            String(date.formatted(hourFormat).prefix(16))
        }
        return Self.endpoint.appending(queryItems: [
            URLQueryItem(name: "latitude", value: String(format: "%.2f", coordinate.latitude)),
            URLQueryItem(name: "longitude", value: String(format: "%.2f", coordinate.longitude)),
            URLQueryItem(name: "hourly", value: "us_aqi,pm2_5"),
            URLQueryItem(name: "timezone", value: "GMT"),
            URLQueryItem(name: "timeformat", value: "unixtime"),
            URLQueryItem(name: "start_hour", value: hour(interval.start)),
            URLQueryItem(name: "end_hour", value: hour(interval.end.addingTimeInterval(-3600)))
        ])
    }
}
