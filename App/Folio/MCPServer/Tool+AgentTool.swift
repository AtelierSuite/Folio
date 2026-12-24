#if os(macOS)
import MCP
import Planner

extension Tool {
    init(_ tool: AgentToolName) {
        let definition = tool.definition
        let properties = definition.parameters.map { parameter in
            (parameter.name, Value.object([
                "type": .string(parameter.kind.rawValue), "description": .string(parameter.description)
            ]))
        }
        self.init(
            name: tool.rawValue,
            title: definition.title,
            description: definition.description,
            inputSchema: .object([
                "type": "object",
                "properties": .object(Dictionary(uniqueKeysWithValues: properties)),
                "required": .array(definition.parameters.filter(\.isRequired).map { .string($0.name) }),
                "additionalProperties": false
            ]),
            annotations: Annotations(
                title: definition.title,
                readOnlyHint: definition.effect == .reads,
                destructiveHint: definition.effect == .changes || definition.effect == .deletes,
                openWorldHint: false
            )
        )
    }
}
#endif
