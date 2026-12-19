import Planner
import SwiftUI

struct ReminderEditorListSection: View {
    @Environment(CalendarStore.self) private var store
    @Binding var draft: ReminderDraft

    private var lists: [PlannerCalendar] {
        store.reminderLists.filter { !$0.isReadOnly || $0.id == draft.listIdentifier }
    }

    var body: some View {
        Section {
            Picker(String(localized: "Field.List", table: "ReminderEditor"), selection: $draft.listIdentifier) {
                if draft.listIdentifier.isEmpty {
                    Text(String(localized: "List.None", table: "ReminderEditor")).tag("")
                }
                ForEach(CalendarAccountGroup.groups(from: lists)) { group in
                    Section(group.title) {
                        ForEach(group.calendars) { list in
                            Label {
                                Text(list.title)
                            } icon: {
                                Image(calendarDot: list.color)
                            }
                            .tag(list.id)
                        }
                    }
                }
            }
            let title = String(localized: "Field.Priority", table: "ReminderEditor")
            LabeledContent(title) {
                Picker(title, selection: $draft.priority) {
                    ForEach([ReminderPriority.none, .low, .medium, .high]) { priority in
                        if let symbol = priority.symbol {
                            Image(systemName: symbol)
                                .accessibilityLabel(priority.title)
                                .tag(priority)
                        } else {
                            Text(priority.title).tag(priority)
                        }
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
        } footer: {
            if lists.isEmpty {
                Text(String(localized: "List.Empty", table: "ReminderEditor"))
            }
        }
    }
}
