import Planner
import SwiftUI

struct RecapToggleSection: View {
    @Environment(RecapCenter.self) private var recap
    @Environment(PermissionCenter.self) private var permissions

    var body: some View {
        Section {
            Toggle(String(localized: "Settings.Toggle", table: "Recap"), isOn: Binding(
                get: { recap.isEnabled },
                set: { isEnabled in
                    Task {
                        if isEnabled {
                            await permissions.request(.notifications)
                        }
                        await recap.setEnabled(isEnabled)
                    }
                }
            ))
            .accessibilityIdentifier("RecapToggle")
        } footer: {
            if recap.isEnabled, permissions.status(of: .notifications) == .denied {
                Text(String(localized: "Settings.NotificationsDenied", table: "Recap"))
            } else {
                Text(String(localized: "Settings.Footer", table: "Recap"))
            }
        }
    }
}
