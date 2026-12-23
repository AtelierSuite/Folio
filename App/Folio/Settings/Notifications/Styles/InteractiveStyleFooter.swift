#if os(iOS)
import ActivityKit
import SwiftUI

struct InteractiveStyleFooter: View {
    @Environment(\.scenePhase) private var phase
    @State private var allowed = ActivityAuthorizationInfo().areActivitiesEnabled

    var body: some View {
        Text(allowed
            ? String(localized: "Footer", table: "ReminderActivities")
            : String(localized: "Disabled", table: "ReminderActivities"))
            .onChange(of: phase) {
                allowed = ActivityAuthorizationInfo().areActivitiesEnabled
            }
    }
}
#endif
