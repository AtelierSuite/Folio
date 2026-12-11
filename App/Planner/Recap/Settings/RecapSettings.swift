import Foundation

public struct RecapSettings: @unchecked Sendable {
    public static let isEnabledKey = "Recap.Enabled"
    public static let triggerKey = "Recap.Trigger"
    public static let minutesKey = "Recap.Minutes"
    public static let earliestMinutesKey = "Recap.EarliestMinutes"
    public static let daysKey = "Recap.Days"
    public static let placeKey = "Recap.Place"

    public static let defaultMinutes = 21 * 60
    public static let defaultEarliestMinutes = 17 * 60

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = AppGroup.userDefaults) {
        self.defaults = defaults
    }

    public var isEnabled: Bool {
        get { defaults.bool(forKey: Self.isEnabledKey) }
        nonmutating set { defaults.set(newValue, forKey: Self.isEnabledKey) }
    }

    public var trigger: RecapTrigger {
        get { defaults.string(forKey: Self.triggerKey).flatMap(RecapTrigger.init(rawValue:)) ?? .time }
        nonmutating set { defaults.set(newValue.rawValue, forKey: Self.triggerKey) }
    }

    /// The recap time, or the latest time when it waits for an arrival home.
    public var minutes: Int {
        get {
            defaults.object(forKey: Self.minutesKey) == nil
                ? Self.defaultMinutes
                : defaults.integer(forKey: Self.minutesKey)
        }
        nonmutating set { defaults.set(newValue, forKey: Self.minutesKey) }
    }

    public var earliestMinutes: Int {
        get {
            defaults.object(forKey: Self.earliestMinutesKey) == nil
                ? Self.defaultEarliestMinutes
                : defaults.integer(forKey: Self.earliestMinutesKey)
        }
        nonmutating set { defaults.set(newValue, forKey: Self.earliestMinutesKey) }
    }

    public var days: RecapDays {
        get { defaults.string(forKey: Self.daysKey).flatMap(RecapDays.init(rawValue:)) ?? .everyDay }
        nonmutating set { defaults.set(newValue.rawValue, forKey: Self.daysKey) }
    }

    public var place: RecapPlace? {
        get {
            guard let data = defaults.data(forKey: Self.placeKey) else { return nil }
            return try? JSONDecoder().decode(RecapPlace.self, from: data)
        }
        nonmutating set {
            if let newValue, let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: Self.placeKey)
            } else {
                defaults.removeObject(forKey: Self.placeKey)
            }
        }
    }
}
