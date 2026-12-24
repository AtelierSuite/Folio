import Foundation

public struct AgentToolDefinition: Sendable {
    public enum Effect: Sendable {
        case reads, adds, overwrites, deletes
    }

    public var isDestructive: Bool {
        effect == .overwrites || effect == .deletes
    }

    public let title: String
    public let description: String
    public let effect: Effect
    public let parameters: [AgentToolParameter]

    init(_ title: String, _ description: String, effect: Effect, parameters: [AgentToolParameter] = []) {
        self.title = title
        self.description = description
        self.effect = effect
        self.parameters = parameters
    }
}

public struct AgentToolParameter: Sendable {
    public enum Kind: String, Sendable {
        case string, integer, boolean
    }

    public let name: String
    public let kind: Kind
    public let description: String
    public let isRequired: Bool

    static func required(_ name: String, _ description: String) -> AgentToolParameter {
        AgentToolParameter(name: name, kind: .string, description: description, isRequired: true)
    }

    static func optional(_ name: String, _ description: String, kind: Kind = .string) -> AgentToolParameter {
        AgentToolParameter(name: name, kind: kind, description: description, isRequired: false)
    }

    static let limit = optional("limit", "Most results to return, 1 to 500. Default 100.", kind: .integer)
}
