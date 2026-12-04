import Planner
import SwiftUI

struct ClothingAlertSettingsSection: View {
    @Environment(PermissionCenter.self) private var permissions
    @AppStorage(ClothingAlertSettings.isEnabledKey) private var isEnabled = false
    @AppStorage(ClothingAlertSettings.minutesKey) private var minutes = ClothingAlertSettings.defaultMinutes

    var body: some View {
        Section {
            Toggle(String(localized: "Settings.Alert", table: "Clothing"), isOn: Binding(
                get: { isEnabled },
                set: { newValue in
                    isEnabled = newValue
                    if newValue {
                        Task { await permissions.request(.notifications) }
                    }
                }
            ))
            .accessibilityIdentifier("ClothingAlertToggle")
            if isEnabled {
                MinutesOfDayPicker(
                    title: String(localized: "Settings.AlertTime", table: "Clothing"),
                    minutes: minutes
                ) { minutes = $0 }
                .accessibilityIdentifier("ClothingAlertTime")
            }
        } footer: {
            if isEnabled, permissions.status(of: .notifications) == .denied {
                Text(String(localized: "Settings.AlertDenied", table: "Clothing"))
            } else {
                Text(String(localized: "Settings.AlertFooter", table: "Clothing"))
            }
        }
    }
}
