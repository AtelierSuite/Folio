#if os(macOS)
import Foundation

/// One run of the server, from opening the port to closing it.
final class MCPServerRun {
    private let service: MCPService
    private var listener: MCPHTTPListener?

    init(service: MCPService) {
        self.service = service
    }

    /// Leaves nothing running when it throws.
    func start(onFailure: @escaping @Sendable (any Error) -> Void) async throws {
        do {
            let service = service
            let listener = try MCPHTTPListener(port: MCPServerSettings.port, onFailure: onFailure) { request in
                let activity = ProcessInfo.processInfo.beginActivity(
                    options: .userInitiatedAllowingIdleSystemSleep, reason: "Answering an MCP request"
                )
                defer { ProcessInfo.processInfo.endActivity(activity) }
                return await service.respond(to: request)
            }
            self.listener = listener
            try await listener.start()
        } catch {
            await stop()
            throw error
        }
    }

    func stop() async {
        await listener?.stop()
        await service.stop()
    }
}
#endif
