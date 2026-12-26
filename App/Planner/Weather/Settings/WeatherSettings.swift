import Foundation

/// Weather preferences in the App Group defaults, so widgets resolve the same location as the app.
public struct WeatherSettings: @unchecked Sendable {
    public static let isEnabledKey = "Weather.Enabled"
    public static let locationModeKey = "Weather.LocationMode"
    public static let chosenPlaceKey = "Weather.ChosenPlace"
    public static let lastLocationFixKey = "Weather.LastLocationFix"
    public static let showsAirQualityKey = "Weather.ShowsAirQuality"

    private let defaults: UserDefaults
    private let isEnabledByDefault: Bool

    public init(defaults: UserDefaults = AppGroup.userDefaults, isEnabledByDefault: Bool = false) {
        self.defaults = defaults
        self.isEnabledByDefault = isEnabledByDefault
    }

    public var isEnabled: Bool {
        get { defaults.object(forKey: Self.isEnabledKey) as? Bool ?? isEnabledByDefault }
        nonmutating set { defaults.set(newValue, forKey: Self.isEnabledKey) }
    }

    public var locationMode: WeatherLocationMode {
        get { defaults.string(forKey: Self.locationModeKey).flatMap(WeatherLocationMode.init) ?? .current }
        nonmutating set { defaults.set(newValue.rawValue, forKey: Self.locationModeKey) }
    }

    /// Air quality comes from Open-Meteo, so turning it off keeps the location with Apple Weather only.
    public var showsAirQuality: Bool {
        get { defaults.object(forKey: Self.showsAirQualityKey) as? Bool ?? true }
        nonmutating set { defaults.set(newValue, forKey: Self.showsAirQualityKey) }
    }

    public var chosenPlace: WeatherPlace? {
        get { defaults.decoded(WeatherPlace.self, forKey: Self.chosenPlaceKey) }
        nonmutating set { defaults.encode(newValue, forKey: Self.chosenPlaceKey) }
    }

    /// The last current location the app saw, for widgets that can't ask for one.
    public var lastLocationFix: WeatherLocationFix? {
        get { defaults.decoded(WeatherLocationFix.self, forKey: Self.lastLocationFixKey) }
        nonmutating set { defaults.encode(newValue, forKey: Self.lastLocationFixKey) }
    }

    public var homeCoordinate: PlannerCoordinate? {
        switch locationMode {
        case .chosen: chosenPlace?.coordinate
        case .current: lastLocationFix?.coordinate
        }
    }
}
