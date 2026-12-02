import Foundation

/// What to wear for a day, judged from the hours people are usually out.
public struct ClothingGuide: Sendable, Hashable {
    public let level: ClothingLevel
    public let coolestCelsius: Double
    public let warmestCelsius: Double
    public let needsUmbrella: Bool

    public init(level: ClothingLevel, coolestCelsius: Double, warmestCelsius: Double, needsUmbrella: Bool) {
        self.level = level
        self.coolestCelsius = coolestCelsius
        self.warmestCelsius = warmestCelsius
        self.needsUmbrella = needsUmbrella
    }

    /// The day swings enough that a layer worn in the morning will come off later.
    public var swingsWidely: Bool {
        warmestCelsius - coolestCelsius >= ClothingAdvisor.wideSwingCelsius && level != .winterGear
    }
}
