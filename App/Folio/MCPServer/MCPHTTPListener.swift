#if os(macOS)
import Foundation
import MCP
import Network
import Planner
import Synchronization

/// Accepts HTTP requests from this Mac only, one per connection.
nonisolated final class MCPHTTPListener: Sendable {
    typealias Responder = @Sendable (HTTPRequestMessage) async -> HTTPResponse

    private struct State {
        var starting: CheckedContinuation<Void, any Error>?
        var stopping: [CheckedContinuation<Void, Never>] = []
        var isStopped = false
        var isClosed = false
        var connections: [ObjectIdentifier: Task<Void, Never>] = [:]
    }

    private static let connectionLimit = 32

    private let listener: NWListener
    private let queue = DispatchQueue(label: "com.tsubuzaki.Folio.MCPServer", qos: .userInitiated)
    private let respond: Responder
    private let onFailure: @Sendable (any Error) -> Void
    private let state = Mutex(State())

    init(port: UInt16, onFailure: @escaping @Sendable (any Error) -> Void, respond: @escaping Responder) throws {
        let parameters = NWParameters.tcp
        parameters.allowLocalEndpointReuse = true
        parameters.requiredLocalEndpoint = .hostPort(
            host: .ipv4(.loopback), port: NWEndpoint.Port(integerLiteral: port)
        )
        listener = try NWListener(using: parameters)
        self.onFailure = onFailure
        self.respond = respond
    }

    /// Returns once connections are accepted, or throws, such as when another app has the port.
    func start() async throws {
        listener.stateUpdateHandler = { [weak self] in self?.listenerDidChange(to: $0) }
        listener.newConnectionHandler = { [weak self] connection in
            guard let self else { return connection.cancel() }
            accept(connection)
        }
        try await withCheckedThrowingContinuation { continuation in
            state.withLock { $0.starting = continuation }
            listener.start(queue: queue)
        }
    }

    /// Cancels the work under way and returns once the port is free.
    func stop() async {
        close()
        await withCheckedContinuation { continuation in
            let isClosed = state.withLock { state in
                if !state.isClosed { state.stopping.append(continuation) }
                return state.isClosed
            }
            if isClosed { continuation.resume() }
        }
    }

    private func close() {
        let connections = state.withLock { state in
            state.isStopped = true
            return Array(state.connections.values)
        }
        listener.cancel()
        connections.forEach { $0.cancel() }
    }

    private func listenerDidChange(to newState: NWListener.State) {
        switch newState {
        case .ready:
            state.withLock { $0.starting.take() }?.resume()
        case .waiting(let error), .failed(let error):
            fail(error)
        case .cancelled:
            let (starting, stopping) = state.withLock { state in
                state.isClosed = true
                return (state.starting.take(), state.stopping)
            }
            starting?.resume(throwing: CancellationError())
            stopping.forEach { $0.resume() }
        default:
            break
        }
    }

    private func fail(_ error: any Error) {
        let (starting, wasStopped) = state.withLock { ($0.starting.take(), $0.isStopped) }
        close()
        if let starting {
            starting.resume(throwing: error)
        } else if !wasStopped {
            onFailure(error)
        }
    }

    private func accept(_ connection: NWConnection) {
        let identifier = ObjectIdentifier(connection)
        let isAccepted = state.withLock { state in
            guard !state.isStopped, state.connections.count < Self.connectionLimit else { return false }
            state.connections[identifier] = Task {
                await MCPConnection(connection: connection, queue: queue).serve(respond)
                self.state.withLock { $0.connections[identifier] = nil }
            }
            return true
        }
        if !isAccepted {
            connection.cancel()
        }
    }
}
#endif
