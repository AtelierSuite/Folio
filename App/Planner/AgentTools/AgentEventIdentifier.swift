import Foundation

/// Carries the start date, so events far from today can be found again, and the calendar, as an invitation
/// can be in two calendars under one identifier.
struct AgentEventIdentifier {
    let storageKey: String
    let calendarIdentifier: String
    let startDate: Date

    init(_ event: CalendarEvent) {
        storageKey = event.reference.storageKey
        calendarIdentifier = event.calendarIdentifier
        startDate = event.scheduledStartDate
    }

    init(_ text: String) throws {
        let parts = text.split(separator: "#", omittingEmptySubsequences: false)
        guard parts.count >= 3, let seconds = parts.last.flatMap({ Int($0) }) else {
            throw AgentToolError.invalidArguments("Unknown event_id. Use one from list_events.")
        }
        storageKey = parts.dropLast(2).joined(separator: "#")
        calendarIdentifier = String(parts[parts.count - 2])
        startDate = Date(timeIntervalSince1970: TimeInterval(seconds))
    }

    var text: String {
        "\(storageKey)#\(calendarIdentifier)#\(Int(startDate.timeIntervalSince1970))"
    }
}
