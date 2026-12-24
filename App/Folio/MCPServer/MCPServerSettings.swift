import Foundation

enum MCPServerSettings {
    static let isEnabledKey = "MCPServer.IsEnabled"
    static let allowsChangesKey = "MCPServer.AllowsChanges"
    static let port: UInt16 = 1695
    static let path = "/mcp"
    static let endpoint = "http://127.0.0.1:\(port)\(path)"

    static func clientConfiguration(token: String) -> String {
        """
        {
          "mcpServers": {
            "folio": {
              "type": "http",
              "url": "\(endpoint)",
              "headers": {
                "Authorization": "Bearer \(token)"
              }
            }
          }
        }
        """
    }
}
