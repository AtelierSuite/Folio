#if os(macOS)
import SwiftUI

struct MCPServerSettingsView: View {
    @Environment(MCPServerController.self) private var server
    @State private var isConfirmingReset = false

    var body: some View {
        @Bindable var server = server
        Form {
            Section {
                Toggle(String(localized: "Toggle", table: "MCPServer"), isOn: $server.isEnabled)
                if let errorMessage = server.errorMessage {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                }
            } footer: {
                Text(String(localized: "Help", table: "MCPServer"))
            }
            if server.isEnabled {
                Section {
                    Toggle(String(localized: "AllowsChanges", table: "MCPServer"), isOn: $server.allowsChanges)
                } footer: {
                    Text(String(localized: "AllowsChanges.Help", table: "MCPServer"))
                }
                Section {
                    LabeledContent(String(localized: "Address", table: "MCPServer")) {
                        Text(verbatim: MCPServerSettings.endpoint)
                            .textSelection(.enabled)
                    }
                    MCPConfigurationCopyButton(
                        configuration: MCPServerSettings.clientConfiguration(token: server.token)
                    )
                    Button(String(localized: "ResetToken", table: "MCPServer"), role: .destructive) {
                        isConfirmingReset = true
                    }
                } header: {
                    Text(String(localized: "Connect.Header", table: "MCPServer"))
                } footer: {
                    Text(String(localized: "Connect.Help", table: "MCPServer"))
                }
            }
        }
        .settingsCategoryStyle(.mcpServer)
        .confirmationDialog(
            String(localized: "ResetToken.Title", table: "MCPServer"), isPresented: $isConfirmingReset
        ) {
            Button(String(localized: "ResetToken", table: "MCPServer"), role: .destructive) {
                server.resetToken()
            }
        } message: {
            Text(String(localized: "ResetToken.Message", table: "MCPServer"))
        }
    }
}
#endif
