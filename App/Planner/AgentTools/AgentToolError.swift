import Foundation

/// Worded for the AI app that made the call, so these stay in English.
public enum AgentToolError: Error, Sendable, Equatable {
    case unknownTool(String)
    case invalidArguments(String)
    case changesNotAllowed
    case noteInUse
    case noteEditedMeanwhile
    case noteNotRenamed

    var message: String {
        switch self {
        case .unknownTool(let name): "Unknown tool: \(name)"
        case .invalidArguments(let reason): reason
        case .changesNotAllowed: "Read-Only Mode is on in Folio's MCP Server settings, so nothing can be changed."
        case .noteInUse: "The user is working in this note in Folio. Nothing was changed. Try again in a while."
        case .noteEditedMeanwhile:
            "The user started typing in this note, so their text was kept instead. Read the note before trying again."
        case .noteNotRenamed: "The note's text was replaced, but the note couldn't be renamed."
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
