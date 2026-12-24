import Foundation

struct AgentCalendarResult: Encodable {
    let id: String
    let title: String
    let account: String
    let isReadOnly: Bool
    let isHidden: Bool
    let isDefault: Bool
}

struct AgentCalendarsResult: Encodable {
    let now: String
    let timeZone: String
    let calendars: [AgentCalendarResult]
    let reminderLists: [AgentCalendarResult]
}
