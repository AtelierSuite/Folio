import Foundation

/// A tool call's arguments, checked against the parameters the tool declares.
struct AgentToolArguments {
    private let values: [String: Value]

    private enum Value: Decodable {
        case string(String), integer(Int), boolean(Bool), null, other

        init(from decoder: any Decoder) throws {
            let container = try decoder.singleValueContainer()
            if container.decodeNil() {
                self = .null
            } else if let boolean = try? container.decode(Bool.self) {
                self = .boolean(boolean)
            } else if let integer = try? container.decode(Int.self) {
                self = .integer(integer)
            } else if let string = try? container.decode(String.self) {
                self = .string(string)
            } else {
                self = .other
            }
        }

        func isKind(_ kind: AgentToolParameter.Kind) -> Bool {
            switch (self, kind) {
            case (.string, .string), (.integer, .integer), (.boolean, .boolean): true
            default: false
            }
        }
    }

    init(_ data: Data, for definition: AgentToolDefinition) throws {
        guard let decoded = try? JSONDecoder().decode([String: Value].self, from: data) else {
            throw AgentToolError.invalidArguments("Arguments must be a JSON object.")
        }
        values = decoded.filter { _, value in
            if case .null = value { false } else { true }
        }
        let parameters = Dictionary(uniqueKeysWithValues: definition.parameters.map { ($0.name, $0) })
        for (name, value) in values {
            guard let parameter = parameters[name] else {
                throw AgentToolError.invalidArguments("Unknown argument: \(name)")
            }
            guard value.isKind(parameter.kind) else {
                throw AgentToolError.invalidArguments("\(name) must be of type \(parameter.kind.rawValue).")
            }
        }
        for parameter in definition.parameters where parameter.isRequired && values[parameter.name] == nil {
            throw AgentToolError.invalidArguments("Missing argument: \(parameter.name)")
        }
    }

    func string(_ name: String) -> String? {
        guard case .string(let string) = values[name] else { return nil }
        return string
    }

    func requiredString(_ name: String) throws -> String {
        guard let string = string(name) else {
            throw AgentToolError.invalidArguments("Missing argument: \(name)")
        }
        return string
    }

    func integer(_ name: String) -> Int? {
        guard case .integer(let integer) = values[name] else { return nil }
        return integer
    }

    func boolean(_ name: String) -> Bool? {
        guard case .boolean(let boolean) = values[name] else { return nil }
        return boolean
    }

    func date(_ name: String, calendar: Calendar) throws -> AgentDate? {
        try string(name).map { try AgentDate($0, calendar: calendar) }
    }
}
