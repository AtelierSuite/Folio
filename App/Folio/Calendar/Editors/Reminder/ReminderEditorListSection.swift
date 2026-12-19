import Planner
import SwiftUI

struct ReminderEditorListSection: View {
    @Binding var draft: ReminderDraft
    let lists: [PlannerCalendar]
    let isNew: Bool

    var body: some View {
        Section {
            if isNew {
                ReminderListPicker(draft: $draft, lists: lists)
            }
            Picker(String(localized: "Field.Priority", table: "ReminderEditor"), selection: $draft.priority) {
                ForEach([ReminderPriority.none, .low, .medium, .high]) { priority in
                    Text(priority.title).tag(priority)
                }
            }
        } footer: {
            if lists.isEmpty {
                Text(String(localized: "List.Empty", table: "ReminderEditor"))
            }
        }
    }
}
