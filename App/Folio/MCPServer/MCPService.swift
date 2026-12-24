#if os(macOS)
import Foundation
import MCP
import Planner

/// Folio's tools behind the MCP SDK, which speaks the protocol. One server answers every AI app.
nonisolated struct MCPService: Sendable {
    private let server: Server
    private let transport: StatelessHTTPServerTransport

    init(
        toolbox: AgentToolbox,
        token: @escaping @Sendable () async -> String,
        isReadOnly: @escaping @Sendable () async -> Bool
    ) async throws {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        server = Server(
            info: Implementation(name: "Folio", version: version ?? "1.0", title: "Folio"),
            instructions: AgentToolbox.instructions,
            capabilities: .init(tools: .init())
        )
        transport = StatelessHTTPServerTransport(validators: [
            OriginValidator.localhost(port: Int(MCPServerSettings.port)),
            MCPTokenValidator(token: token),
            AcceptHeaderValidator(mode: .requiresJSON),
            ContentTypeValidator(),
            ProtocolVersionValidator()
        ])
        await server.setHandler(for: ListTools.self) { _, _ in
            let isReadOnly = await isReadOnly()
            let tools = AgentToolName.allCases.filter { !isReadOnly || $0.definition.effect == .reads }
            return ListTools.Result(tools: tools.map(Tool.init))
        }
        await server.setHandler(for: CallTool.self) { parameters, _ in
            do {
                let result = try await toolbox.call(
                    parameters.name,
                    arguments: try JSONEncoder().encode(parameters.arguments ?? [:]),
                    allowsChanges: !(await isReadOnly())
                )
                return CallTool.Result(content: [.text(String(bytes: result, encoding: .utf8) ?? "")])
            } catch {
                return CallTool.Result(content: [.text(AgentToolError.message(for: error))], isError: true)
            }
        }
        try await server.start(transport: transport)
    }

    func respond(to message: HTTPRequestMessage) async -> HTTPResponse {
        guard message.path == MCPServerSettings.path else {
            return .error(statusCode: 404, .invalidRequest("Not Found"))
        }
        return await transport.handleRequest(HTTPRequest(
            method: message.method,
            headerFields: message.headers.map { ($0.name, $0.value) },
            body: message.body,
            path: message.path
        ))
    }

    func stop() async {
        await server.stop()
    }
}
#endif
