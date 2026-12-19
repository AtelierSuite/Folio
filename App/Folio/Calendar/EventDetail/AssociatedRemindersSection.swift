import Planner
import SwiftUI

struct AssociatedRemindersSection: View {
    @Environment(CalendarStore.self) private var store
    let eventStart: Date
    let reminders: [ReminderItem]
    let onOpen: (ReminderItem) -> Void

    var body: some View {
        let sections = ReminderInbox.sections(from: reminders, lists: store.reminderLists)
        ForEach(sections) { section in
            Section {
                ForEach(section.reminders) { reminder in
                    AgendaReminderRow(reminder: reminder, eventStart: eventStart) { onOpen(reminder) }
                }
            } header: {
                if sections.count > 1, let list = section.list {
                    Text(list.title)
                } else {
                    Text(String(localized: "Title", table: "AssociatedReminders"))
                }
            }
        }
    }
}
