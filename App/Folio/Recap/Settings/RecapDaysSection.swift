import Planner
import SwiftUI

struct RecapDaysSection: View {
    @Environment(RecapCenter.self) private var recap

    var body: some View {
        Section {
            Picker(String(localized: "Settings.Days", table: "Recap"), selection: Binding(
                get: { recap.days },
                set: { days in Task { await recap.setDays(days) } }
            )) {
                Text(String(localized: "Days.EveryDay", table: "Recap")).tag(RecapDays.everyDay)
                Text(String(localized: "Days.Workdays", table: "Recap")).tag(RecapDays.workdays)
            }
            .accessibilityIdentifier("RecapDays")
        } footer: {
            if recap.days == .workdays {
                Text(String(localized: "Settings.WorkdaysFooter", table: "Recap"))
            }
        }
    }
}
