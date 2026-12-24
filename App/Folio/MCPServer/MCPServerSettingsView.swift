#if os(macOS)
import SwiftUI

struct MCPServerSettingsView: View {
    @Environment(MCPServerController.self) private var server

    var body: some View {
        @Bindable var server = server
        Form {
            Section {
                Toggle(String(localized: "Enable", table: "MCPServer"), isOn: $server.isEnabled)
                Toggle(String(localized: "ReadOnly", table: "MCPServer"), isOn: $server.isReadOnly)
                    .disabled(!server.isEnabled)
                if let errorMessage = server.errorMessage {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                }
            } footer: {
                Text(String(localized: "Help", table: "MCPServer"))
            }
            if server.isRunning {
                Section {
                    LabeledContent(String(localized: "Endpoint", table: "MCPServer")) {
                        Text(verbatim: MCPServerSettings.endpoint)
                            .textSelection(.enabled)
                    }
                    LabeledContent(String(localized: "Configuration", table: "MCPServer")) {
                        MCPConfigurationCopyButton(
                            configuration: MCPServerSettings.clientConfiguration(token: server.token)
                        )
                        Button(String(localized: "RegenerateToken", table: "MCPServer")) {
                            server.regenerateToken()
                        }
                    }
                } footer: {
                    Text(String(localized: "Configuration.Help", table: "MCPServer"))
                }
            }
        }
        .settingsCategoryStyle(.mcpServer)
    }
}
#endif
