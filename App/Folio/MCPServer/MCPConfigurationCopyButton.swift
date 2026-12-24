#if os(macOS)
import SwiftUI

struct MCPConfigurationCopyButton: View {
    let configuration: String
    @State private var copies = 0
    @State private var isCopied = false

    var body: some View {
        Button {
            EventPasteboard.copy(configuration)
            copies += 1
        } label: {
            Text(
                isCopied
                    ? String(localized: "Copied", table: "MCPServer")
                    : String(localized: "CopyConfiguration", table: "MCPServer")
            )
        }
        .task(id: copies) {
            guard copies > 0 else { return }
            isCopied = true
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled {
                isCopied = false
            }
        }
    }
}
#endif
