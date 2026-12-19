import Foundation

public enum CurrentEvents {
    public struct Option: Equatable, Sendable {
        public let title: String
        public let time: Date
    }

    public enum Reference: Equatable, Sendable {
        case clear
        case choose([Option])
        case confirm(Option)
    }

    public static func isHappening(_ event: CalendarEvent, at moment: Date) -> Bool {
        !event.isAllDay && event.startDate <= moment && moment < event.endDate
    }

    /// Whether a time taken from the start or end of one of `events` points at an event the user clearly meant:
    /// one named in `request`, or the only one happening at `moment`. Otherwise gives the events to ask about,
    /// each with its own matching start or end.
    public static func reference(
        for time: Date, among events: [CalendarEvent], at moment: Date, request: String
    ) -> Reference {
        func touches(_ date: Date) -> Bool { abs(date.timeIntervalSince(time)) < 60 }
        let touching = events.filter { !$0.isAllDay && (touches($0.startDate) || touches($0.endDate)) }
        guard let first = touching.first, !touching.contains(where: { request.localizedStandardContains($0.title) })
        else { return .clear }
        func options(_ candidates: [CalendarEvent], atEnd: Bool) -> [Option] {
            Dictionary(candidates.map { ($0.title, atEnd ? $0.endDate : $0.startDate) }) { earliest, _ in earliest }
                .map(Option.init).sorted { $0.title < $1.title }
        }
        if let current = touching.first(where: { isHappening($0, at: moment) }) {
            let rivals = options(events.filter { isHappening($0, at: moment) }, atEnd: touches(current.endDate))
            return rivals.count > 1 ? .choose(rivals) : .clear
        }
        guard Calendar.current.isDate(time, inSameDayAs: moment) else { return .clear }
        let candidates = options(touching, atEnd: touches(first.endDate))
        if candidates.count > 1 { return .choose(candidates) }
        return candidates.first.map(Reference.confirm) ?? .clear
    }
}
