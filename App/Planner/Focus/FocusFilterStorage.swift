import Foundation

/// Kept in the App Group so widgets follow the Focus too, and never synced, as each device runs its own filter.
public struct FocusFilterStorage: @unchecked Sendable {
    public static let activeFilterKey = "Focus.ActiveFilter"
    public static let didChangeNotification = Notification.Name("FocusFilterStorage.DidChange")

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = AppGroup.userDefaults) {
        self.defaults = defaults
    }

    public var activeFilter: FocusFilter {
        get {
            guard let data = defaults.data(forKey: Self.activeFilterKey),
                  let filter = try? JSONDecoder().decode(FocusFilter.self, from: data) else { return .unfiltered }
            return filter
        }
        nonmutating set {
            if newValue.isUnfiltered {
                defaults.removeObject(forKey: Self.activeFilterKey)
            } else {
                defaults.set(try? JSONEncoder().encode(newValue), forKey: Self.activeFilterKey)
            }
        }
    }
}
