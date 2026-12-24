import Foundation

extension EventDraft {
    public static let defaultDuration: TimeInterval = 3600

    public static func newEvent(
        on day: Date,
        calendarIdentifier: String,
        location: EventLocation? = nil,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> EventDraft {
        let startDate = defaultStartDate(on: day, now: now, calendar: calendar)
        return EventDraft(
            calendarIdentifier: calendarIdentifier,
            startDate: startDate,
            endDate: startDate.addingTimeInterval(defaultDuration),
            timeZone: calendar.timeZone,
            location: location
        )
    }

    /// Starts when `interval` starts and fills at most the usual length of a new event.
    public static func newEvent(
        in interval: DateInterval,
        location: EventLocation? = EventLocationSettings().defaultLocation,
        calendar: Calendar = .current
    ) -> EventDraft {
        EventDraft(
            calendarIdentifier: "",
            startDate: interval.start,
            endDate: interval.start.addingTimeInterval(min(interval.duration, defaultDuration)),
            timeZone: calendar.timeZone,
            location: location
        )
    }

    static func defaultStartDate(on day: Date, now: Date, calendar: Calendar) -> Date {
        let startOfDay = calendar.startOfDay(for: day)
        guard calendar.isDate(day, inSameDayAs: now),
              let currentHour = calendar.dateInterval(of: .hour, for: now),
              let nextHour = calendar.date(byAdding: .hour, value: 1, to: currentHour.start),
              calendar.isDate(nextHour, inSameDayAs: now) else {
            return calendar.date(bySettingHour: 9, minute: 0, second: 0, of: startOfDay) ?? startOfDay
        }
        return nextHour
    }

    static func allDayEnd(from startDate: Date, to endDate: Date, calendar: Calendar) -> Date {
        let lastDay = calendar.startOfDay(for: max(endDate.addingTimeInterval(-1), startDate))
        return calendar.date(byAdding: .day, value: 1, to: lastDay) ?? startDate
    }

    public mutating func setAllDay(_ isAllDay: Bool, calendar: Calendar = .current) {
        guard isAllDay != self.isAllDay else { return }
        self.isAllDay = isAllDay
        if isAllDay {
            startDate = calendar.startOfDay(for: startDate)
            endDate = Self.allDayEnd(from: startDate, to: endDate, calendar: calendar)
            timeZone = nil
        } else {
            startDate = Self.defaultStartDate(on: startDate, now: .now, calendar: calendar)
            endDate = startDate.addingTimeInterval(Self.defaultDuration)
            timeZone = calendar.timeZone
        }
        alerts = alerts.isEmpty ? [] : [EventAlert.defaultAlert(isAllDay: isAllDay)]
    }

    /// All-day events keep their number of days, which aren't all 24 hours long.
    public mutating func moveStart(to newStart: Date, calendar: Calendar = .current) {
        guard !isAllDay else {
            let end = Self.allDayEnd(from: startDate, to: endDate, calendar: calendar)
            let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: startDate), to: end)
            startDate = newStart
            endDate = calendar.date(byAdding: days, to: calendar.startOfDay(for: newStart)) ?? newStart
            return
        }
        let currentDuration = max(duration, 0)
        startDate = newStart
        endDate = newStart.addingTimeInterval(currentDuration)
    }
}
