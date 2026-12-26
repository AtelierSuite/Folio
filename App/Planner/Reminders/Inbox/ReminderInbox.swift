import Foundation

public enum ReminderInbox {
    public static func reminders(from reminders: [ReminderItem], completedSince: Date) -> [ReminderItem] {
        reminders
            .filter { $0.dueDate == nil && ReminderListContents.isShown($0, completedSince: completedSince) }
            .sorted(by: ReminderListContents.displayOrder)
    }
}
