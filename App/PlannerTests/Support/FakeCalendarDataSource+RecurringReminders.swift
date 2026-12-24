import Foundation
@testable import Planner

extension FakeCalendarDataSource.State {
    /// Like EventKit, moves the series on by a week and leaves a completed copy behind.
    mutating func advanceRecurringReminder(identifier: String) {
        guard let index = reminders.firstIndex(where: { $0.id == identifier && $0.isRecurring }),
              let dueDate = reminders[index].dueDate else { return }
        let series = reminders[index]
        let copyIdentifier = UUID().uuidString
        reminders.append(ReminderItem(
            reference: CalendarItemReference(
                externalIdentifier: copyIdentifier, localIdentifier: copyIdentifier,
                calendarIdentifier: series.listIdentifier, title: series.title, startDate: dueDate
            ),
            listIdentifier: series.listIdentifier,
            title: series.title,
            dueDate: dueDate,
            hasDueTime: series.hasDueTime,
            isCompleted: true,
            completionDate: .now
        ))
        var draft = ReminderDraft(series)
        draft.dueDate = dueDate.addingTimeInterval(7 * 86_400)
        reminders[index] = series.applying(draft)
    }
}
