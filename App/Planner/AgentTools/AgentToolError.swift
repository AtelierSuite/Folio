import Foundation

/// Worded for the AI app that made the call, so these stay in English.
public enum AgentToolError: Error, Sendable, Equatable {
    case unknownTool(String)
    case invalidArguments(String)
    case changesNotAllowed

    var message: String {
        switch self {
        case .unknownTool(let name): "Unknown tool: \(name)"
        case .invalidArguments(let reason): reason
        case .changesNotAllowed: "Changes are turned off. The user can allow them in Folio's MCP Server settings."
        }
    }

    public static func message(for error: any Error) -> String {
        switch error {
        case let error as AgentToolError: error.message
        case let error as PlannerIntentError: String(localized: error.localizedStringResource)
        default: error.localizedDescription
        }
    }
}
