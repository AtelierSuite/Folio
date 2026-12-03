import Foundation

/// The US EPA AQI bands.
public enum AirQualityLevel: String, Sendable, Hashable, CaseIterable {
    case good
    case moderate
    case unhealthyForSensitiveGroups
    case unhealthy
    case veryUnhealthy
    case hazardous

    public init(usAQI: Int) {
        switch usAQI {
        case ..<51: self = .good
        case 51..<101: self = .moderate
        case 101..<151: self = .unhealthyForSensitiveGroups
        case 151..<201: self = .unhealthy
        case 201..<301: self = .veryUnhealthy
        default: self = .hazardous
        }
    }
}
