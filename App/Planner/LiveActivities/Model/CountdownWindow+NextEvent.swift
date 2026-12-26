import Foundation

extension CountdownWindow {
    public func nextEvent(in events: [CalendarEvent], at now: Date) -> CalendarEvent? {
        events
            .filter { $0.startDate > now && availability(for: $0, at: now).state != nil }
            .min { $0.startDate < $1.startDate }
    }
}
