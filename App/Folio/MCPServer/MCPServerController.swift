#if os(macOS)
import Foundation
import Network
import Observation
import Planner

/// Runs the MCP server while it's turned on, and answers AI apps that have the access token.
@Observable
final class MCPServerController {
    private(set) var token = ""
    private(set) var isRunning = false
    private(set) var errorMessage: String?
    var isEnabled: Bool {
        didSet {
            defaults.set(isEnabled, forKey: MCPServerSettings.isEnabledKey)
            if isEnabled {
                start()
            } else {
                stop()
            }
        }
    }
    var allowsChanges: Bool {
        didSet { defaults.set(allowsChanges, forKey: MCPServerSettings.allowsChangesKey) }
    }

    @ObservationIgnored private let toolbox: AgentToolbox
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var listener: MCPHTTPListener?
    @ObservationIgnored private var generation = 0

    init(calendarStore: CalendarStore, notesLibrary: NotesLibrary, defaults: UserDefaults = .standard) {
        toolbox = AgentToolbox(calendarStore: calendarStore, notesLibrary: notesLibrary)
        self.defaults = defaults
        isEnabled = defaults.bool(forKey: MCPServerSettings.isEnabledKey)
        allowsChanges = defaults.bool(forKey: MCPServerSettings.allowsChangesKey)
    }

    static func started(with calendarStore: CalendarStore, _ notesLibrary: NotesLibrary) -> MCPServerController {
        let controller = MCPServerController(calendarStore: calendarStore, notesLibrary: notesLibrary)
        if controller.isEnabled {
            controller.start()
        }
        return controller
    }

    func start() {
        guard listener == nil else { return }
        if token.isEmpty {
            token = MCPAccessToken.loadOrCreate()
        }
        errorMessage = nil
        generation += 1
        let generation = generation
        do {
            listener = try MCPHTTPListener(port: MCPServerSettings.port) { [weak self] state in
                Task { @MainActor in self?.listenerDidChange(to: state, generation: generation) }
            } respond: { [weak self] request in
                await self?.respond(to: request) ?? MCPHTTPListener.Response(status: 503)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func stop() {
        generation += 1
        listener?.cancel()
        listener = nil
        isRunning = false
        errorMessage = nil
    }

    func resetToken() {
        token = MCPAccessToken.create()
    }

    private func listenerDidChange(to state: NWListener.State, generation: Int) {
        guard generation == self.generation else { return }
        switch state {
        case .ready:
            isRunning = true
            errorMessage = nil
        case .waiting(let error):
            isRunning = false
            errorMessage = error.localizedDescription
        case .failed(let error):
            stop()
            errorMessage = error.localizedDescription
        default:
            break
        }
    }

    private func respond(to request: HTTPRequestMessage) async -> MCPHTTPListener.Response {
        guard isEnabled else { return MCPHTTPListener.Response(status: 503) }
        guard request.path == MCPServerSettings.path else { return MCPHTTPListener.Response(status: 404) }
        guard MCPAccessToken.isValid(authorization: request.headers["authorization"], for: token) else {
            return MCPHTTPListener.Response(status: 401, headers: ["WWW-Authenticate": "Bearer"])
        }
        let activity = ProcessInfo.processInfo.beginActivity(
            options: .userInitiatedAllowingIdleSystemSleep, reason: "Answering an MCP request"
        )
        defer { ProcessInfo.processInfo.endActivity(activity) }
        return await MCPRequestResponder(toolbox: toolbox, allowsChanges: allowsChanges).respond(to: request)
    }
}
#endif
