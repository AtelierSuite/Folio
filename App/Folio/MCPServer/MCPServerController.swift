#if os(macOS)
import AppKit
import MCP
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
            guard isEnabled != oldValue else { return }
            defaults.set(isEnabled, forKey: MCPServerSettings.isEnabledKey)
            matchSetting()
        }
    }
    var isReadOnly: Bool {
        didSet { defaults.set(isReadOnly, forKey: MCPServerSettings.isReadOnlyKey) }
    }

    @ObservationIgnored private let toolbox: AgentToolbox
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var run: MCPServerRun?
    @ObservationIgnored private var transition: Task<Void, Never>?

    init(calendarStore: CalendarStore, notesLibrary: NotesLibrary, defaults: UserDefaults = .standard) {
        toolbox = AgentToolbox(calendarStore: calendarStore, notesLibrary: notesLibrary, isShowingDialog: {
            NSApplication.shared.modalWindow != nil
                || NSApplication.shared.windows.contains { $0.attachedSheet != nil }
        })
        self.defaults = defaults
        isEnabled = defaults.bool(forKey: MCPServerSettings.isEnabledKey)
        isReadOnly = defaults.bool(forKey: MCPServerSettings.isReadOnlyKey)
    }

    static func started(with calendarStore: CalendarStore, _ notesLibrary: NotesLibrary) -> MCPServerController {
        let controller = MCPServerController(calendarStore: calendarStore, notesLibrary: notesLibrary)
        if controller.isEnabled {
            controller.matchSetting()
        }
        return controller
    }

    func regenerateToken() {
        do {
            token = try MCPAccessToken.create()
            errorMessage = nil
        } catch {
            show(error)
        }
    }

    /// Changes run one after another, so turning the server off and on again finds the port free.
    private func matchSetting() {
        enqueue { [weak self] in
            guard let self else { return }
            if isEnabled {
                await start()
            } else {
                errorMessage = nil
                await stop()
            }
        }
    }

    private func enqueue(_ change: @escaping () async -> Void) {
        let previous = transition
        transition = Task {
            await previous?.value
            await change()
        }
    }

    private func start() async {
        guard run == nil else { return }
        errorMessage = nil
        do {
            if token.isEmpty {
                token = try MCPAccessToken.loadOrCreate()
            }
            let service = try await MCPService(
                toolbox: toolbox,
                token: { [weak self] in await self?.token ?? "" },
                isReadOnly: { [weak self] in await self?.isReadOnly ?? true }
            )
            let run = MCPServerRun(service: service)
            try await run.start { [weak self, weak run] error in
                Task { @MainActor in
                    guard let self, let run else { return }
                    self.runDidFail(run, error)
                }
            }
            self.run = run
            isRunning = true
        } catch {
            show(error)
        }
    }

    private func stop() async {
        let stoppedRun = run
        run = nil
        isRunning = false
        await stoppedRun?.stop()
    }

    /// Ignores a failure that arrives after a newer server has started.
    private func runDidFail(_ failedRun: MCPServerRun, _ error: any Error) {
        enqueue { [weak self] in
            guard let self, run === failedRun else { return }
            await stop()
            show(error)
        }
    }

    private func show(_ error: any Error) {
        errorMessage = if let error = error as? NWError, case .posix(.EADDRINUSE) = error {
            String(
                format: String(localized: "PortInUse", table: "MCPServer"),
                MCPServerSettings.port.formatted(.number.grouping(.never))
            )
        } else {
            error.localizedDescription
        }
    }
}
#endif
