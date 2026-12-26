import Foundation

public struct EventLocationSettings {
    public static let defaultLocationKey = "Events.DefaultLocation"
    public static let savedLocationsKey = "Events.SavedLocations"

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = AppGroup.userDefaults) {
        self.defaults = defaults
    }

    public var defaultLocation: EventLocation? {
        get { defaults.decoded(EventLocation.self, forKey: Self.defaultLocationKey) }
        nonmutating set { defaults.encode(newValue, forKey: Self.defaultLocationKey) }
    }

    public var savedLocations: [SavedLocation] {
        get { defaults.decoded([SavedLocation].self, forKey: Self.savedLocationsKey) ?? [] }
        nonmutating set { defaults.encode(newValue.isEmpty ? nil : newValue, forKey: Self.savedLocationsKey) }
    }
}
