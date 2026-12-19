import SwiftUI

struct SearchFilterChip<Content: View>: View {
    let title: String
    let icon: Image
    let isActive: Bool
    @ViewBuilder let content: Content

    var body: some View {
        Menu {
            content
        } label: {
            Label { Text(title) } icon: { icon }
                .font(.subheadline)
        }
        .menuIndicator(.visible)
        .buttonStyle(.bordered)
        .tint(isActive ? .accentColor : .secondary)
        .fixedSize()
    }
}
