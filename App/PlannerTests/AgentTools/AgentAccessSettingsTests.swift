import Foundation
import Testing
@testable import Planner

struct AgentAccessSettingsTests {
    @Test func isReadOnlyUntilTurnedOff() throws {
        let suiteName = "AgentAccessSettingsTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        #expect(AgentAccessSettings(defaults: defaults).isReadOnly)

        AgentAccessSettings(defaults: defaults).isReadOnly = false
        #expect(!AgentAccessSettings(defaults: defaults).isReadOnly)

        AgentAccessSettings(defaults: defaults).isReadOnly = true
        #expect(AgentAccessSettings(defaults: defaults).isReadOnly)
    }
}
