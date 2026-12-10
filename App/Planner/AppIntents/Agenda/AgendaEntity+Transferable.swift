import CoreTransferable
import Foundation

/// Lets Siri pass a day's agenda to another app, such as Mail or Messages, as text.
extension AgendaEntity: Transferable {
    public static var transferRepresentation: some TransferRepresentation {
        ProxyRepresentation(exporting: \.plainTextSummary)
    }

    var plainTextSummary: String {
        let allDay = String(localized: "AllDay", table: "Notifications", bundle: #bundle)
        let eventLines = events.map { event in
            let time = event.isAllDay
                ? allDay
                : IntentDateText.timeRange(from: event.startDate, to: event.endDate, isAllDay: false, now: day)
            return "- \(time) \(event.title)"
        }
        let reminderLines = reminders.map { "- [ ] \($0.title)" }
        return ([IntentDateText.day(day)] + eventLines + reminderLines).joined(separator: "\n")
    }
}
