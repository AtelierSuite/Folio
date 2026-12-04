import Foundation

/// What to wear for a day, judged from the hours people are usually out.
public struct ClothingGuide: Sendable, Hashable {
    public let level: ClothingLevel
    public let coolestCelsius: Double
    public let warmestCelsius: Double
    public let needsUmbrella: Bool
    /// The average relative humidity, from 0 to 1, while people are out.
    public let humidity: Double?
    /// The worst US AQI while people are out.
    public let peakAQI: Int?

    public init(
        level: ClothingLevel,
        coolestCelsius: Double,
        warmestCelsius: Double,
        needsUmbrella: Bool,
        humidity: Double? = nil,
        peakAQI: Int? = nil
    ) {
        self.level = level
        self.coolestCelsius = coolestCelsius
        self.warmestCelsius = warmestCelsius
        self.needsUmbrella = needsUmbrella
        self.humidity = humidity
        self.peakAQI = peakAQI
    }

    public var typicalCelsius: Double {
        (coolestCelsius + warmestCelsius) / 2
    }

    /// The day swings enough that a layer worn in the morning will come off later.
    public var swingsWidely: Bool {
        warmestCelsius - coolestCelsius >= ClothingAdvisor.wideSwingCelsius && level != .winterGear
    }

    public var airQuality: AirQualityLevel? {
        peakAQI.map(AirQualityLevel.init(usAQI:))
    }

    public var mask: MaskAdvice? {
        switch airQuality {
        case .unhealthy, .veryUnhealthy, .hazardous: return .unhealthyAir
        case .unhealthyForSensitiveGroups: return .sensitiveAir
        default: break
        }
        if let humidity, humidity <= ClothingAdvisor.dryHumidity {
            return .dryAir
        }
        return nil
    }
}
