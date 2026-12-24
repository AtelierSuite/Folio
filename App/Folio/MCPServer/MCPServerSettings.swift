import Foundation

enum MCPServerSettings {
    static let isEnabledKey = "MCPServer.IsEnabled"
    static let isReadOnlyKey = "MCPServer.IsReadOnly"
    nonisolated static let port: UInt16 = 1695
    nonisolated static let path = "/mcp"
    static let endpoint = "http://127.0.0.1:\(port)\(path)"

    static func clientConfiguration(token: String) -> String {
        let server: [String: Any] = [
            "type": "http", "url": endpoint, "headers": ["Authorization": "Bearer \(token)"]
        ]
        let data = try? JSONSerialization.data(
            withJSONObject: ["mcpServers": ["folio": server]],
            options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        )
        return data.flatMap { String(bytes: $0, encoding: .utf8) } ?? ""
    }
}
