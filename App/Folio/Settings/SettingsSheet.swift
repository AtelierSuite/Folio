import SwiftUI

struct SettingsSheet<Content: View, Footer: View>: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    var subtitle: String?
    var height: CGFloat = 540
    var closeRole = ButtonRole.confirm
    @ViewBuilder let content: () -> Content
    /// Sits opposite the close button in the Mac's bottom bar.
    @ViewBuilder let footer: () -> Footer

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
                footer()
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

extension SettingsSheet where Footer == EmptyView {
    init(
        title: String,
        subtitle: String? = nil,
        height: CGFloat = 540,
        closeRole: ButtonRole = .confirm,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.init(title: title, subtitle: subtitle, height: height, closeRole: closeRole, content: content) {
            EmptyView()
        }
    }
}
