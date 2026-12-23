import Planner
import SwiftUI

struct NotificationStyleCalendarRow: View {
    @Environment(NotificationScheduler.self) private var scheduler
    let calendar: PlannerCalendar
    @Binding var style: NotificationAlertStyle

    var body: some View {
        if scheduler.styleOptions(for: calendar.kind).count > 1 {
            NotificationStyleGallery(kind: calendar.kind, selection: style, onSelect: select)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("NotificationStyle.\(calendar.title)")
        }
        TimeSensitiveToggle(style: style, onChange: select)
    }

    private func select(_ newValue: NotificationAlertStyle) async {
        style = newValue
        await scheduler.setDefaultStyle(newValue, forCalendar: calendar.id)
    }
}
