import Foundation

enum StaleReminderAlerts {
    /// A recurring reminder completed elsewhere stays incomplete with a later due date, so that also counts.
    static func identifiers(
        delivered: [String: CalendarItemReference],
        incomplete: [ReminderItem]
    ) -> [String] {
        delivered.compactMap { identifier, alertReference in
            let live = incomplete.first { $0.reference.identifiesSameItem(as: alertReference) }
            guard let live else { return identifier }
            if let alertDue = alertReference.startDate, let liveDue = live.dueDate, liveDue > alertDue {
                return identifier
            }
            return nil
        }
    }
}
