import Planner
import SwiftUI

struct AllDayAlertTimeRow: View {
    @Environment(NotificationScheduler.self) private var scheduler
    let calendar: PlannerCalendar
    @State private var minutes = 0

    var body: some View {
        MinutesOfDayPicker(title: String(localized: "AllDay.Title", table: "Notifications"), minutes: minutes) {
            minutes = $0
            Task { await scheduler.setAllDayAlertMinutes(minutes, forCalendar: calendar.id) }
        }
        .accessibilityIdentifier("AllDayAlertTime.\(calendar.title)")
        .onAppear {
            minutes = scheduler.allDayAlertMinutes(forCalendar: calendar.id)
        }
    }
}
