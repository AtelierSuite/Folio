import Planner
import SwiftUI

struct NotificationStyleSection: View {
    @Environment(NotificationScheduler.self) private var scheduler
    @Binding var style: NotificationAlertStyle?
    let kind: CalendarItemKind
    let calendarIdentifier: String

    var body: some View {
        if scheduler.isEnabled {
            Section {
                NotificationStylePicker(
                    kind: kind,
                    selection: style,
                    inheritedStyle: scheduler.defaultStyle(forCalendar: calendarIdentifier)
                ) { style = $0 }
                .accessibilityIdentifier("NotificationStyleOverride")
                TimeSensitiveToggle(style: style) { newValue in
                    style = newValue
                }
            }
        }
    }
}
