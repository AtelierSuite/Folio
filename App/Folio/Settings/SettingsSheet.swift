import SwiftUI

struct SettingsSheet<Content: View>: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    var subtitle: String?
    var height: CGFloat = 540
    var closeRole = ButtonRole.confirm
    @ViewBuilder let content: () -> Content

    var body: some View {
        #if os(macOS)
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.title3.bold())
                if let subtitle {
                    Text(subtitle)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.top, 20)
            content()
            Divider()
            HStack {
                Spacer()
                Button(role: closeRole) { dismiss() }
                    .keyboardShortcut(closeRole == .cancel ? .cancelAction : .defaultAction)
            }
            .padding(16)
        }
        .frame(width: 460, height: height)
        #else
        NavigationStack {
            content()
                .navigationTitle(title)
                .toolbarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: closeRole == .cancel ? .cancellationAction : .confirmationAction) {
                        Button(role: closeRole) { dismiss() }
                    }
                }
        }
        #endif
    }
}
