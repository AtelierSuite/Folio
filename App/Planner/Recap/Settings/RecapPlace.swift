import Foundation

public struct RecapPlace: Codable, Sendable, Hashable {
    public var name: String
    public var coordinate: PlannerCoordinate

    public init(name: String, coordinate: PlannerCoordinate) {
        self.name = name
        self.coordinate = coordinate
    }
}
