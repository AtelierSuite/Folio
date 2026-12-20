import Foundation

public struct RecapSummary: Sendable {
    public let recap: RecapDay
    public let tomorrow: [CalendarEvent]
    public let timedReminders: [Date]

    public var highlights: [CalendarEvent] {
        let events = recap.events
        guard events.count > 3 else { return events }
        let ranked = events.sorted { first, second in
            if first.isAllDay != second.isAllDay { return !first.isAllDay }
            if first.isRecurring != second.isRecurring { return !first.isRecurring }
            return first.startDate < second.startDate
        }
        let preferred = ranked.filter { !$0.isAllDay && !$0.isRecurring }
        let selected = preferred.count > 3
            ? [preferred[0].id, preferred[preferred.count / 2].id, preferred[preferred.count - 1].id]
            : ranked.prefix(3).map(\.id)
        return events.filter { selected.contains($0.id) }
    }

    public var firstAppointment: CalendarEvent? {
        tomorrow.first { !$0.isAllDay && $0.startDate >= recap.day.end }
    }

    public func availableTimes(calendar: Calendar = .current, now: Date = .now) -> [Date] {
        let start = recap.day.end
        return (16..<42).compactMap { index in
            guard let time = calendar.date(
                bySettingHour: index / 2, minute: index % 2 * 30, second: 0, of: start
            ), time > now else { return nil }
            let end = time.addingTimeInterval(1800)
            guard !tomorrow.contains(where: { !$0.isAllDay && $0.startDate < end && $0.endDate > time }),
                  !timedReminders.contains(where: { time <= $0 && $0 < end }) else { return nil }
            return time
        }
    }
}
