import Foundation

public struct AgentAccessSettings {
    static let isReadOnlyKey = "MCPServer.IsReadOnly"

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// On until the user turns it off, as AI apps can delete things for good.
    public var isReadOnly: Bool {
        get { defaults.object(forKey: Self.isReadOnlyKey) == nil || defaults.bool(forKey: Self.isReadOnlyKey) }
        nonmutating set { defaults.set(newValue, forKey: Self.isReadOnlyKey) }
    }
}
