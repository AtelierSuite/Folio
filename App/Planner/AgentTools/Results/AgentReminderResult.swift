import Foundation

struct AgentReminderResult: Encodable {
    let id: String
    let title: String
    let due: String?
    let listId: String
    let list: String?
    let notes: String?
    let isCompleted: Bool
    let isRecurring: Bool

    init(_ reminder: ReminderItem, listTitle: String?, calendar: Calendar) {
        id = reminder.reference.storageKey
        title = reminder.title
        due = reminder.dueDate.map { AgentDate.text(for: $0, hasTime: reminder.hasDueTime, calendar: calendar) }
        listId = reminder.listIdentifier
        list = listTitle
        notes = reminder.notes
        isCompleted = reminder.isCompleted
        isRecurring = reminder.isRecurring
    }
}
