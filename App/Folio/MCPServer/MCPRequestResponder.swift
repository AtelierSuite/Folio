#if os(macOS)
import Foundation
import MCP
import Planner

/// Answers MCP requests with Folio's tools. Each request gets its own server, as the stateless transport
/// tells responses apart only by an ID that two AI apps can both use.
struct MCPRequestResponder {
    let toolbox: AgentToolbox
    let allowsChanges: Bool

    func respond(to message: HTTPRequestMessage) async -> MCPHTTPListener.Response {
        let transport = StatelessHTTPServerTransport()
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        let server = Server(
            name: "Folio",
            version: version ?? "1.0",
            title: "Folio",
            instructions: toolbox.instructions,
            capabilities: .init(tools: .init(listChanged: false))
        )
        let tools = AgentToolName.allCases.filter { allowsChanges || $0.definition.effect == .reads }.map(Tool.init)
        await server.withMethodHandler(ListTools.self) { _ in ListTools.Result(tools: tools) }
        await server.withMethodHandler(CallTool.self) { await call($0) }
        do {
            try await server.start(transport: transport)
        } catch {
            return MCPHTTPListener.Response(status: 500)
        }
        let response = await transport.handleRequest(HTTPRequest(
            method: message.method, headers: message.headers, body: message.body, path: message.path
        ))
        await server.stop()
        return MCPHTTPListener.Response(
            status: response.statusCode, headers: response.headers, body: response.bodyData ?? Data()
        )
    }

    private func call(_ parameters: CallTool.Parameters) async -> CallTool.Result {
        do {
            let result = try await toolbox.call(
                parameters.name,
                arguments: try JSONEncoder().encode(parameters.arguments ?? [:]),
                allowsChanges: allowsChanges
            )
            return Self.result(String(bytes: result, encoding: .utf8) ?? "")
        } catch {
            return Self.result(AgentToolError.message(for: error), isError: true)
        }
    }

    private static func result(_ text: String, isError: Bool = false) -> CallTool.Result {
        CallTool.Result(content: [.text(text: text, annotations: nil, _meta: nil)], isError: isError)
    }
}
#endif
