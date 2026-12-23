import Planner
import SwiftUI

struct TimeSensitiveToggle: View {
    @Environment(\.platformCapabilities) private var capabilities
    let style: NotificationAlertStyle?
    let onChange: (NotificationAlertStyle) async -> Void

    var body: some View {
        if style?.option == .standard, capabilities.supports(.timeSensitiveNotifications) {
            Toggle(String(localized: "Style.TimeSensitive", table: "NotificationStyles"), isOn: isOn)
                .accessibilityIdentifier("TimeSensitiveToggle")
        }
    }

    private var isOn: Binding<Bool> {
        Binding(
            get: { style == .timeSensitive },
            set: { newValue in
                Task { await onChange(newValue ? .timeSensitive : .standard) }
            }
        )
    }
}
