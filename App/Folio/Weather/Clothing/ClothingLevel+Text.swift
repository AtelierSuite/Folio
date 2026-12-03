import Foundation
import Planner

extension ClothingLevel {
    var imageName: String {
        switch self {
        case .tShirt: "ClothingTShirt"
        case .longSleeves: "ClothingLongSleeves"
        case .layers: "ClothingLayers"
        case .jacket: "ClothingJacket"
        case .winterGear: "ClothingWinterGear"
        }
    }

    var title: String {
        switch self {
        case .tShirt: String(localized: "Level.TShirt", table: "Clothing")
        case .longSleeves: String(localized: "Level.LongSleeves", table: "Clothing")
        case .layers: String(localized: "Level.Layers", table: "Clothing")
        case .jacket: String(localized: "Level.Jacket", table: "Clothing")
        case .winterGear: String(localized: "Level.WinterGear", table: "Clothing")
        }
    }

    var advice: String {
        switch self {
        case .tShirt: String(localized: "Advice.TShirt", table: "Clothing")
        case .longSleeves: String(localized: "Advice.LongSleeves", table: "Clothing")
        case .layers: String(localized: "Advice.Layers", table: "Clothing")
        case .jacket: String(localized: "Advice.Jacket", table: "Clothing")
        case .winterGear: String(localized: "Advice.WinterGear", table: "Clothing")
        }
    }
}

extension ClothingGuide {
    var temperatureRange: String {
        String(
            format: String(localized: "Guide.Range", table: "Clothing"),
            WeatherFormatting.temperature(coolestCelsius), WeatherFormatting.temperature(warmestCelsius)
        )
    }

    var compactTemperatureRange: String {
        String(
            format: String(localized: "Guide.CompactRange", table: "Clothing"),
            WeatherFormatting.temperature(coolestCelsius), WeatherFormatting.temperature(warmestCelsius)
        )
    }

    var compactHumidityText: String? {
        humidity.map(WeatherFormatting.chance)
    }

    var notes: [String] {
        var notes: [String] = []
        if swingsWidely {
            notes.append(String(localized: "Guide.Swing", table: "Clothing"))
        }
        if needsUmbrella {
            notes.append(String(localized: "Guide.Umbrella", table: "Clothing"))
        }
        if let mask {
            notes.append(mask.text)
        }
        return notes
    }

    var humidityText: String? {
        humidity.map {
            String(format: String(localized: "Guide.Humidity", table: "Clothing"), WeatherFormatting.chance($0))
        }
    }

    var airQualityText: String? {
        guard let peakAQI, let airQuality else { return nil }
        return String(
            format: String(localized: "Guide.AirQuality", table: "Clothing"),
            peakAQI.formatted(), airQuality.title
        )
    }

    var summary: String {
        ([temperatureRange, level.advice] + notes).joined(separator: " ")
    }
}
