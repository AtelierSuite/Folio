import Foundation
import Planner

extension ClothingLevel {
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

    var notes: [String] {
        var notes: [String] = []
        if swingsWidely {
            notes.append(String(localized: "Guide.Swing", table: "Clothing"))
        }
        if needsUmbrella {
            notes.append(String(localized: "Guide.Umbrella", table: "Clothing"))
        }
        return notes
    }

    var summary: String {
        ([temperatureRange, level.advice] + notes).joined(separator: " ")
    }
}
