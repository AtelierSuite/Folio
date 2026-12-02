import Foundation

public enum ClothingLevel: String, Sendable, Hashable, CaseIterable, Codable {
    case tShirt
    case longSleeves
    case layers
    case jacket
    case winterGear

    public var symbolName: String {
        switch self {
        case .tShirt: "tshirt.fill"
        case .longSleeves: "hanger"
        case .layers: "jacket"
        case .jacket: "jacket.fill"
        case .winterGear: "coat.fill"
        }
    }

    /// The lowest typical daytime temperature, in Celsius, at which this level is enough.
    static func level(forTypicalCelsius celsius: Double) -> ClothingLevel {
        switch celsius {
        case 23...: .tShirt
        case 18..<23: .longSleeves
        case 13..<18: .layers
        case 6..<13: .jacket
        default: .winterGear
        }
    }
}
