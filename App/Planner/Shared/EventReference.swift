import Foundation

public enum EventReference: Equatable, Sendable {
    case current
    case next
    case named(String)

    public enum Boundary: String, Sendable {
        case start
        case end
    }

    public enum Resolution: Equatable, Sendable {
        case event(CalendarEvent)
        case choose([CalendarEvent])
        case unmatched([CalendarEvent])
        case missing
    }

    public enum Reply: Equatable, Sendable {
        case option(Int)
        case unclear
        case other
    }

    public static func isHappening(_ event: CalendarEvent, at moment: Date) -> Bool {
        !event.isAllDay && event.startDate <= moment && moment < event.endDate
    }

    public func resolve(in events: [CalendarEvent], at moment: Date) -> Resolution {
        var seen = Set<CalendarItemReference>()
        let timed = events
            .filter { !$0.isAllDay && $0.endDate > moment && seen.insert($0.reference).inserted }
            .sorted { ($0.startDate, $0.endDate, $0.title) < ($1.startDate, $1.endDate, $1.title) }
        switch self {
        case .current:
            return Self.resolution(timed.filter { Self.isHappening($0, at: moment) })
        case .next:
            let upcoming = timed.filter { $0.startDate > moment }
            return Self.resolution(upcoming.filter { $0.startDate == upcoming.first?.startDate })
        case .named(let name):
            let query = name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !query.isEmpty else { return timed.isEmpty ? .missing : .unmatched(timed) }
            let matches = timed.filter {
                $0.title.localizedStandardContains(query) || query.localizedStandardContains($0.title)
            }
            guard !matches.isEmpty else { return timed.isEmpty ? .missing : .unmatched(timed) }
            var titles = Set<String>()
            return Self.resolution(matches.filter { titles.insert($0.title.lowercased()).inserted })
        }
    }

    private static func resolution(_ events: [CalendarEvent]) -> Resolution {
        guard let first = events.first else { return .missing }
        return events.count == 1 ? .event(first) : .choose(events)
    }

    public static func time(
        for event: CalendarEvent, boundary: Boundary, offsetMinutes: Int
    ) -> Date {
        let anchor = boundary == .start ? event.startDate : event.endDate
        return anchor.addingTimeInterval(TimeInterval(offsetMinutes) * 60)
    }

    /// Reads a reply to a numbered list of events without a model: its number or its exact title.
    /// Anything else carrying a number is treated as a change of plan, never as a choice.
    public static func reply(_ text: String, choosingFrom titles: [String]) -> Reply {
        let answer = text.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        let exact = titles.indices.filter { titles[$0].compare(answer, options: [.caseInsensitive]) == .orderedSame }
        if exact.count == 1 { return .option(exact[0]) }
        if let number = Int(answer) { return titles.indices.contains(number - 1) ? .option(number - 1) : .other }
        return answer.contains(where: \.isNumber) ? .other : .unclear
    }
}
