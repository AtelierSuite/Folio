import Planner
import SwiftUI

extension AirQualityLevel {
    var title: String {
        switch self {
        case .good: String(localized: "AirQuality.Good", table: "Clothing")
        case .moderate: String(localized: "AirQuality.Moderate", table: "Clothing")
        case .unhealthyForSensitiveGroups: String(localized: "AirQuality.SensitiveGroups", table: "Clothing")
        case .unhealthy: String(localized: "AirQuality.Unhealthy", table: "Clothing")
        case .veryUnhealthy: String(localized: "AirQuality.VeryUnhealthy", table: "Clothing")
        case .hazardous: String(localized: "AirQuality.Hazardous", table: "Clothing")
        }
    }

    var color: Color {
        switch self {
        case .good: .green
        case .moderate: .yellow
        case .unhealthyForSensitiveGroups: .orange
        case .unhealthy: .red
        case .veryUnhealthy: .purple
        case .hazardous: .brown
        }
    }
}

extension MaskAdvice {
    var text: String {
        switch self {
        case .unhealthyAir: String(localized: "Mask.UnhealthyAir", table: "Clothing")
        case .sensitiveAir: String(localized: "Mask.SensitiveAir", table: "Clothing")
        case .dryAir: String(localized: "Mask.DryAir", table: "Clothing")
        }
    }

    var shortText: String {
        switch self {
        case .unhealthyAir: String(localized: "Note.Mask.UnhealthyAir", table: "Clothing")
        case .sensitiveAir: String(localized: "Note.Mask.SensitiveAir", table: "Clothing")
        case .dryAir: String(localized: "Note.Mask.DryAir", table: "Clothing")
        }
    }

    var tintColor: Color {
        switch self {
        case .unhealthyAir: .red
        case .sensitiveAir: .orange
        case .dryAir: .secondary
        }
    }
}
