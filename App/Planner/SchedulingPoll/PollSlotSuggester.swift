import Foundation

public enum PollSlotSuggester {
    public static func suggestions(
        around preferredStart: Date,
        duration: TimeInterval,
        busy events: [CalendarEvent],
        excluding taken: [Date],
        count: Int = 3,
        calendar: Calendar = .current,
        now: Date = .now
    ) -> [Date] {
        let hour = calendar.component(.hour, from: preferredStart)
        let minute = calendar.component(.minute, from: preferredStart)
        let timedEvents = events.filter { !$0.isAllDay }
        let buffer: TimeInterval = 30 * 60
        let firstDay = calendar.startOfDay(for: max(preferredStart, now))
        var results: [Date] = []
        for dayOffset in 0..<21 {
            guard results.count < count,
                  let day = calendar.date(byAdding: .day, value: dayOffset, to: firstDay) else { continue }
            if taken.contains(where: { calendar.isDate($0, inSameDayAs: day) }) { continue }
            for hourShift in [0, 1, -1, 2] {
                guard let start = calendar.date(
                    bySettingHour: min(max(hour + hourShift, 7), 21), minute: minute, second: 0, of: day
                ), start > now else { continue }
                let slot = DateInterval(start: start.addingTimeInterval(-buffer), duration: duration + buffer * 2)
                let isFree = !timedEvents.contains {
                    DateInterval(start: $0.startDate, end: max($0.endDate, $0.startDate)).intersects(slot)
                }
                if isFree {
                    results.append(start)
                    break
                }
            }
        }
        return results
    }
}
