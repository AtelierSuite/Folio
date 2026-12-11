import Foundation

/// When the recap prompt goes out: the days it runs on, its time and, when it waits for an arrival
/// home, the window an arrival counts in.
public struct RecapPlan: Sendable, Equatable {
    public static let daysAhead = 2
    public static let arrivalDelay: TimeInterval = 5 * 60

    public var trigger: RecapTrigger
    public var minutes: Int
    public var earliestMinutes: Int
    public var days: RecapDays
    public var workdays: Set<Int>
    public var calendar: Calendar

    public init(
        trigger: RecapTrigger,
        minutes: Int,
        earliestMinutes: Int,
        days: RecapDays,
        workdays: Set<Int>,
        calendar: Calendar = .autoupdatingCurrent
    ) {
        self.trigger = trigger
        self.minutes = minutes
        self.earliestMinutes = earliestMinutes
        self.days = days
        self.workdays = workdays
        self.calendar = calendar
    }

    public init(settings: RecapSettings, workdays: Set<Int>, calendar: Calendar = .autoupdatingCurrent) {
        self.init(
            trigger: settings.trigger,
            minutes: settings.minutes,
            earliestMinutes: settings.earliestMinutes,
            days: settings.days,
            workdays: workdays,
            calendar: calendar
        )
    }

    public func isRecapDay(_ date: Date) -> Bool {
        switch days {
        case .everyDay: true
        case .workdays: workdays.contains(calendar.component(.weekday, from: date))
        }
    }

    public func fireDate(on day: Date) -> Date? {
        calendar.date(byAdding: .minute, value: minutes, to: calendar.startOfDay(for: day))
    }

    /// The upcoming days' recap times, today's included while it hasn't passed.
    public func upcomingFireDates(after now: Date) -> [Date] {
        let today = calendar.startOfDay(for: now)
        return (0..<Self.daysAhead).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: today),
                  isRecapDay(day),
                  let fireDate = fireDate(on: day),
                  fireDate > now else { return nil }
            return fireDate
        }
    }

    public func arrivalWindow(on day: Date) -> DateInterval? {
        guard trigger == .arrival, isRecapDay(day) else { return nil }
        let start = calendar.startOfDay(for: day)
        guard let earliest = calendar.date(byAdding: .minute, value: earliestMinutes, to: start),
              let latest = fireDate(on: day),
              earliest < latest else { return nil }
        return DateInterval(start: earliest, end: latest)
    }

    public func acceptsArrival(at date: Date) -> Bool {
        guard let window = arrivalWindow(on: date) else { return false }
        return window.start <= date && date < window.end
    }

    /// Whether the recap for the day containing `date` is due by now, for showing it in the app.
    public func isDue(at date: Date) -> Bool {
        guard isRecapDay(date) else { return false }
        let start = calendar.startOfDay(for: date)
        let dueMinutes = trigger == .arrival ? min(earliestMinutes, minutes) : minutes
        guard let due = calendar.date(byAdding: .minute, value: dueMinutes, to: start) else { return false }
        return date >= due
    }
}
