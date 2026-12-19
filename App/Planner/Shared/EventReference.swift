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
        case missing

        public var events: [CalendarEvent] {
            switch self {
            case .event(let event): [event]
            case .choose(let events): events
            case .missing: []
            }
        }
    }

    public enum Reply: Equatable, Sendable {
        case option(Int)
        case unclear
        case other
    }

    public static func isHappening(_ event: CalendarEvent, at moment: Date) -> Bool {
        !event.isAllDay && event.startDate <= moment && moment < event.endDate
    }

    public func resolve(
        in events: [CalendarEvent], at moment: Date, calendar: Calendar = .current
    ) -> Resolution {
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
            return Self.resolution(Self.matches(for: name, in: timed, calendar: calendar))
        }
    }

    public static func resolution(_ events: [CalendarEvent]) -> Resolution {
        guard let first = events.first else { return .missing }
        return events.count == 1 ? .event(first) : .choose(events)
    }

    /// The best title matches, in the order given. Same-title events on later days are left out.
    private static func matches(
        for name: String, in events: [CalendarEvent], calendar: Calendar
    ) -> [CalendarEvent] {
        let query = folded(name)
        let queryWords = words(in: query).subtracting(["my", "the"])
        guard !queryWords.isEmpty else { return [] }
        let scores = events.map { event -> Int in
            let title = folded(event.title)
            let titleWords = words(in: title).subtracting(["my", "the"])
            guard !titleWords.isEmpty else { return 0 }
            if title == query { return Int.max }
            if queryWords.isSubset(of: titleWords) { return queryWords.count }
            if titleWords.isSubset(of: queryWords) { return titleWords.count }
            return 0
        }
        guard let best = scores.max(), best > 0 else { return [] }
        var firstDays: [String: Date] = [:]
        return zip(events, scores).filter { $0.1 == best }.map(\.0).filter { event in
            let day = calendar.startOfDay(for: event.startDate)
            let first = firstDays[folded(event.title), default: day]
            firstDays[folded(event.title)] = first
            return day == first
        }
    }

    private static func folded(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func words(in text: String) -> Set<String> {
        var words = Set<String>()
        text.enumerateSubstrings(in: text.startIndex..., options: .byWords) { word, _, _, _ in
            if let word { words.insert(word) }
        }
        return words
    }

    public static func time(
        for event: CalendarEvent, boundary: Boundary, offsetMinutes: Int
    ) -> Date {
        let anchor = boundary == .start ? event.startDate : event.endDate
        return anchor.addingTimeInterval(TimeInterval(offsetMinutes) * 60)
    }

    /// Reads a reply to a numbered list of events without a model: its number or its exact title.
    public static func reply(_ text: String, choosingFrom titles: [String]) -> Reply {
        let answer = folded(text).trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        let exact = titles.indices.filter { folded(titles[$0]) == answer }
        if exact.count == 1 { return .option(exact[0]) }
        if let number = Int(answer) { return titles.indices.contains(number - 1) ? .option(number - 1) : .other }
        return .unclear
    }

    public static func matchingStart(
        in answer: String, options: [CalendarEvent], calendar: Calendar = .current
    ) -> Int? {
        let text = folded(answer)
        let times = text.matches(of: /(?:^|[^0-9])([0-9]{1,2})(?::([0-9]{2})\s*([ap]m)?|\s*([ap]m)|時(?![0-9]))/)
        guard times.count == 1, let match = times.first, var hour = Int(match.1), hour < 24 else { return nil }
        let minute = match.2.flatMap { Int($0) } ?? 0
        if let period = match.3 ?? match.4 {
            guard (1...12).contains(hour) else { return nil }
            hour = hour % 12 + (period == "pm" ? 12 : 0)
        }
        let matches = options.indices.filter { index in
            let time = calendar.dateComponents([.hour, .minute], from: options[index].startDate)
            return time.hour == hour && time.minute == minute
        }
        return matches.count == 1 ? matches.first : nil
    }

    /// Whether the digits in a reply allow it to mean the given option: none, or that option's number alone.
    public static func digits(in text: String, allow option: Int) -> Bool {
        let numbers = folded(text).split { !$0.isASCII || !$0.isNumber }.compactMap { Int($0) }
        return numbers.isEmpty || numbers == [option + 1]
    }
}
