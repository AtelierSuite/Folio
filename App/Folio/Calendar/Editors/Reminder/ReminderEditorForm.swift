import Planner
import SwiftUI

struct ReminderEditorForm: View {
    @Environment(CalendarStore.self) private var store
    @Binding var draft: ReminderDraft
    @Binding var urlText: String
    @Binding var alertStyle: NotificationAlertStyle?
    @Binding var earlyAlerts: [ReminderEarlyAlert]
    let isReadOnly: Bool
    let canDelete: Bool
    let canConvert: Bool
    let isNew: Bool
    let defaultDate: Date
    let onConvert: () -> Void
    let onDelete: () -> Void

    var body: some View {
        let lists = store.reminderLists.filter { !$0.isReadOnly || $0.id == draft.listIdentifier }
        Form {
            if !isNew {
                ReminderEditorHeader(draft: $draft, lists: lists, isReadOnly: isReadOnly)
            }
            if isReadOnly {
                Section {
                    Label(String(localized: "ReadOnly.Notice", table: "ReminderEditor"), systemImage: "lock.fill")
                        .foregroundStyle(.secondary)
                }
            }
            Group {
                ReminderEditorDetailsSection(draft: $draft, urlText: $urlText, isNew: isNew)
                ReminderEditorListSection(draft: $draft, lists: lists, isNew: isNew)
                ReminderEditorDateSection(draft: $draft, defaultDate: defaultDate)
                if draft.canRepeat {
                    ReminderEditorRepeatSection(recurrence: $draft.recurrence, dueDate: draft.dueDate)
                }
                ReminderEditorAlertsSection(draft: $draft, earlyAlerts: $earlyAlerts)
                NotificationStyleSection(style: $alertStyle, calendarIdentifier: draft.listIdentifier)
            }
            .disabled(isReadOnly)
            Section {
                if canConvert {
                    Button(String(localized: "Action.ConvertToEvent", table: "ReminderEditor"), action: onConvert)
                        .accessibilityIdentifier("ReminderEditor.ConvertToEvent")
                }
                if canDelete {
                    Button(
                        String(localized: "Action.Delete", table: "ReminderEditor"),
                        role: .destructive,
                        action: onDelete
                    )
                }
            } footer: {
                Text(String(localized: "Note.Unavailable", table: "ReminderEditor"))
            }
        }
        .formStyle(.grouped)
    }
}
