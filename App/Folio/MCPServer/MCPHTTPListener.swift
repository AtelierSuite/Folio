#if os(macOS)
import Foundation
import Network
import Planner

/// Accepts HTTP requests from this Mac only, one per connection.
nonisolated final class MCPHTTPListener: Sendable {
    struct Response: Sendable {
        let status: Int
        var headers: [String: String] = [:]
        var body = Data()
    }

    private static let readTimeout: Duration = .seconds(30)

    private let listener: NWListener

    init(
        port: UInt16,
        onStateChange: @escaping @Sendable (NWListener.State) -> Void,
        respond: @escaping @Sendable (HTTPRequestMessage) async -> Response
    ) throws {
        let parameters = NWParameters.tcp
        parameters.allowLocalEndpointReuse = true
        parameters.requiredLocalEndpoint = .hostPort(
            host: .ipv4(.loopback), port: NWEndpoint.Port(integerLiteral: port)
        )
        listener = try NWListener(using: parameters)
        listener.stateUpdateHandler = onStateChange
        listener.newConnectionHandler = { connection in
            connection.start(queue: .global(qos: .userInitiated))
            Task { await Self.serve(connection, respond) }
        }
        listener.start(queue: .global(qos: .userInitiated))
    }

    func cancel() {
        listener.cancel()
    }

    private static func serve(
        _ connection: NWConnection, _ respond: @Sendable (HTTPRequestMessage) async -> Response
    ) async {
        let timeout = Task {
            try await Task.sleep(for: readTimeout)
            connection.cancel()
        }
        let result = await receiveRequest(from: connection)
        timeout.cancel()
        switch result {
        case .complete(let request): await send(await respond(request), over: connection)
        case .malformed: await send(Response(status: 400), over: connection)
        case .tooLarge: await send(Response(status: 413), over: connection)
        case .incomplete: break
        }
        connection.cancel()
    }

    private static func receiveRequest(from connection: NWConnection) async -> HTTPRequestMessage.ParseResult {
        var received = Data()
        while let bytes = await nextBytes(from: connection) {
            received.append(bytes)
            let result = HTTPRequestMessage.parse(received)
            if result != .incomplete { return result }
        }
        return .incomplete
    }

    private static func nextBytes(from connection: NWConnection) async -> Data? {
        await withCheckedContinuation { continuation in
            connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { data, _, _, _ in
                continuation.resume(returning: data.flatMap { $0.isEmpty ? nil : $0 })
            }
        }
    }

    private static func send(_ response: Response, over connection: NWConnection) async {
        let headers = response.headers.merging(
            ["Content-Length": "\(response.body.count)", "Connection": "close"]
        ) { _, new in new }
        let head = "HTTP/1.1 \(response.status) \(HTTPURLResponse.localizedString(forStatusCode: response.status))\r\n"
            + headers.map { "\($0): \($1)\r\n" }.joined()
            + "\r\n"
        await withCheckedContinuation { continuation in
            connection.send(
                content: Data(head.utf8) + response.body, contentContext: .finalMessage, isComplete: true,
                completion: .contentProcessed { _ in continuation.resume() }
            )
        }
    }
}
#endif
