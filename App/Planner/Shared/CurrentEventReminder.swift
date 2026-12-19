import Foundation

public struct CurrentEventReminder {
    public let title: String

    public init?(_ input: String) {
        let japanese = #/
            (?:今|現在)の(?:イベント|予定|会議)(?:が終わった(?:あと|後)|の後|のあと|終了後)に?[、,\s]*
            (.+?)(?:ように?|ことを|のを)リマインドして(?:くれ|ください)?[。！!]?
            /#
        let english = #/
            (?:please\s+)?remind\s+me\s+to\s+(.+?)\s+(?:after|when)\s+
            (?:(?:my|the)\s+current|this)\s+(?:event|meeting)(?:\s+ends)?[.!]?
            /#
        let match = input.wholeMatch(of: japanese) ?? input.wholeMatch(of: english.ignoresCase())
        guard let match else { return nil }
        title = match.1.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, !title.contains(/^\d+\s*(?:分|時間|日)後/) else { return nil }
    }

    public func endTime(in events: [CalendarEvent], at now: Date) -> Date? {
        let current = events.filter { !$0.isAllDay && $0.startDate <= now && now < $0.endDate }
        return current.count == 1 ? current.first?.endDate : nil
    }
}
