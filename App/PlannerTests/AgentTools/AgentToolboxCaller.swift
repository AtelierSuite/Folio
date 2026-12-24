import Foundation
import Testing
@testable import Planner

@MainActor
struct AgentToolboxCaller {
    let toolbox: AgentToolbox

    func call(
        _ tool: AgentToolName, _ arguments: [String: Any] = [:], allowsChanges: Bool = true
    ) async throws -> [String: Any] {
        let data = try JSONSerialization.data(withJSONObject: arguments)
        let result = try await toolbox.call(tool.rawValue, arguments: data, allowsChanges: allowsChanges)
        return try #require(try JSONSerialization.jsonObject(with: result) as? [String: Any])
    }
}
