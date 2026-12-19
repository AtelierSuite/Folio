import Foundation

public struct ReminderSettings: @unchecked Sendable {
    public static let overduePolicyKey = "Reminders.OverduePolicy"
    public static let defaultOverduePolicy = OverdueReminderPolicy.carryForward
    public static let groupsWithEventsKey = "Reminders.GroupsWithEvents"
    public static let defaultGroupsWithEvents = true

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = AppGroup.userDefaults) {
        self.defaults = defaults
    }

    public var overduePolicy: OverdueReminderPolicy {
        get {
            defaults.string(forKey: Self.overduePolicyKey).flatMap(OverdueReminderPolicy.init(rawValue:))
                ?? Self.defaultOverduePolicy
        }
        nonmutating set { defaults.set(newValue.rawValue, forKey: Self.overduePolicyKey) }
    }

    public var groupsWithEvents: Bool {
        get {
            defaults.object(forKey: Self.groupsWithEventsKey) as? Bool ?? Self.defaultGroupsWithEvents
        }
        nonmutating set { defaults.set(newValue, forKey: Self.groupsWithEventsKey) }
    }
}
