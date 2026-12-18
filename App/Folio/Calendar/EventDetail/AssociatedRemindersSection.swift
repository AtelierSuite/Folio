import Planner
import SwiftUI

struct AssociatedRemindersSection: View {
    @State private var openedReminder: ReminderItem?
    let reminders: [ReminderItem]

    var body: some View {
        Section(String(localized: "Title", table: "AssociatedReminders")) {
            ForEach(reminders) { reminder in
                AgendaReminderRow(reminder: reminder, showsDueTime: false) { openedReminder = reminder }
            }
        }
        .sheet(item: $openedReminder) { reminder in
            ReminderEditorView(reminder: reminder)
        }
    }
}
