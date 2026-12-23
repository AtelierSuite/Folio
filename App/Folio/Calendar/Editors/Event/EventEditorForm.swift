import Planner
import SwiftUI

struct EventEditorForm: View {
    @Binding var draft: EventDraft
    @Binding var urlText: String
    @Binding var alertStyle: NotificationAlertStyle?
    @Binding var arrivalAlert: EventLocationAlertChoice
    @Binding var leaveAlert: EventLocationAlertChoice
    let reference: CalendarItemReference?
    let calendars: [PlannerCalendar]
    let focusesTitle: Bool
    var poll: Binding<PollDraft>?

    private var isPolling: Bool { poll?.wrappedValue.isPolling == true }

    var body: some View {
        Form {
            Section {
                TextField(String(localized: "Field.Title", table: "EventEditor"), text: $draft.title)
                    .focusedOnAppear(focusesTitle)
                EventLocationRow(location: $draft.location)
            }
            #if os(iOS)
            .listSectionMargins(.bottom, poll == nil ? nil : 6)
            #endif
            if let poll {
                PollModeSection(poll: poll, draft: $draft)
            }
            if let poll, isPolling {
                PollOptionsSection(poll: poll, preferredStart: draft.startDate)
            } else {
                EventLeaveAlertSection(choice: $leaveAlert, reference: reference, hasLocation: draft.location != nil)
                EventArrivalAlertSection(
                    choice: $arrivalAlert, reference: reference, hasLocation: draft.location != nil
                )
                EventDateSection(draft: $draft)
                EventRecurrenceSection(recurrence: $draft.recurrence, startDate: draft.startDate)
            }
            Section {
                EventCalendarPicker(selection: $draft.calendarIdentifier, calendars: calendars)
            }
            if !isPolling {
                EventAlertsSection(alerts: $draft.alerts, isAllDay: draft.isAllDay)
                NotificationStyleSection(style: $alertStyle, kind: .event, calendarIdentifier: draft.calendarIdentifier)
            }
            EventDetailsSection(urlText: $urlText, notes: $draft.notes)
        }
        .formStyle(.grouped)
        .scrollDismissesKeyboard(.interactively)
    }
}
