import Planner
import SwiftUI

struct RecapSettingsView: View {
    @Environment(RecapCenter.self) private var recap
    @Environment(PermissionCenter.self) private var permissions

    var body: some View {
        Form {
            if recap.isEnabled && recap.trigger == .arrival {
                AlwaysLocationPromptSection(
                    authorization: recap.authorization,
                    isMonitoringAvailable: recap.isMonitoringAvailable,
                    table: "Recap"
                )
            }
            RecapToggleSection()
            if recap.isEnabled {
                RecapTimingSection()
                RecapDaysSection()
            }
        }
        .settingsCategoryStyle(.recap)
        .onChange(of: permissions.status(of: .location), initial: true) {
            recap.refreshAuthorization()
        }
    }
}
