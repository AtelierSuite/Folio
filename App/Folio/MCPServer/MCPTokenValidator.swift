#if os(macOS)
import MCP

/// The SDK's own bearer token check needs an OAuth sign-in server.
nonisolated struct MCPTokenValidator: HTTPRequestValidator {
    let token: @Sendable () async -> String

    func validate(_ request: HTTPRequest, context: HTTPValidationContext) async -> HTTPResponse? {
        let headers = request.values(forHeader: HTTPHeaderName.authorization)
        guard headers.count == 1, MCPAccessToken.isValid(authorization: headers[0], for: await token()) else {
            return .error(
                statusCode: 401, .invalidRequest("Unauthorized"), headers: ["WWW-Authenticate": "Bearer"]
            )
        }
        return nil
    }
}
#endif
