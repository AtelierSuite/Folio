#if os(macOS)
import Foundation
import Network
import Synchronization

/// Finds out whether a client that has closed its side is still there. Closing the connection looks the same
/// as only finishing sending until something is sent back.
nonisolated final class MCPClientProbe: Sendable {
    static let interval = Duration.seconds(1)

    private let connection: NWConnection
    /// Something the client ignores at this point of the response, or nil when there is nothing like that.
    private let message = Mutex<Data?>(Data("HTTP/1.1 102 Processing\r\n\r\n".utf8))

    init(connection: NWConnection) {
        self.connection = connection
    }

    func startStreaming() {
        message.withLock { $0 = Data(": \n\n".utf8) }
    }

    /// Nothing is sent once this returns, so a probe never ends up inside a response.
    func stop() {
        message.withLock { $0 = nil }
    }

    func send() async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            message.withLock { message in
                guard let message else { return continuation.resume() }
                connection.send(content: message, completion: .contentProcessed { error in
                    if let error { continuation.resume(throwing: error) } else { continuation.resume() }
                })
            }
        }
    }
}
#endif
