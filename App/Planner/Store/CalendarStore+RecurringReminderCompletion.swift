import Foundation

extension CalendarStore {
    func completedOccurrence(of series: ReminderItem, since startDate: Date) async -> ReminderItem? {
        // EventKit may round completion dates down to the second.
        let interval = DateInterval(start: startDate.addingTimeInterval(-1), end: max(startDate, .now) + 60)
        return await source.completedReminders(in: interval)
            .filter {
                $0.id != series.id && $0.listIdentifier == series.listIdentifier
                    && $0.title == series.title && $0.dueDate == series.dueDate
            }
            .max { ($0.completionDate ?? .distantPast) < ($1.completionDate ?? .distantPast) }
    }

    func reopenOccurrence(of series: ReminderItem, completedSince startDate: Date) async throws {
        guard let occurrence = await completedOccurrence(of: series, since: startDate) else {
            throw CalendarDataSourceError.itemNotFound
        }
        try await source.updateReminder(
            identifier: series.reference.localIdentifier, with: ReminderDraft(series).normalized()
        )
        try await source.deleteReminder(identifier: occurrence.reference.localIdentifier)
        await reloadAfterOwnReminderChange()
    }
}
