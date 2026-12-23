#if os(iOS)
import ActivityKit
#endif
import Planner
import SwiftUI

struct CalendarNotificationDetailView: View {
    let calendar: PlannerCalendar
    let player: NotificationSoundPreviewPlayer
    @Binding var style: NotificationAlertStyle
    #if os(iOS)
    @Environment(\.scenePhase) private var phase
    @State private var activitiesAllowed = ActivityAuthorizationInfo().areActivitiesEnabled
    #endif

    var body: some View {
        Form {
            Section {
                NotificationStyleCalendarRow(calendar: calendar, style: $style)
                NotificationSoundPicker(kind: calendar.kind, calendar: calendar, player: player)
            } header: {
                Text(String(localized: "Row.Title", table: "NotificationStyles"))
            } footer: {
                #if os(iOS)
                if style == .interactive && !activitiesAllowed {
                    Text(String(localized: "Disabled", table: "ReminderActivities"))
                }
                #endif
            }
            if calendar.kind == .event {
                Section {
                    AllDayAlertTimeRow(calendar: calendar)
                }
            }
        }
        .formStyle(.grouped)
        .accessibilityIdentifier("CalendarNotificationDetail.\(calendar.title)")
        #if os(iOS)
        .onChange(of: phase, initial: true) {
            activitiesAllowed = ActivityAuthorizationInfo().areActivitiesEnabled
        }
        #endif
    }
}
