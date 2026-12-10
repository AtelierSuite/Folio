import Foundation

/// Siri passes a day as year, month and day without a time zone, so it is read in the person's calendar
/// rather than as an instant that could fall on the day before or after.
public enum IntentDay {
    public static func date(from components: DateComponents?, now: Date = .now, calendar: Calendar = .current) -> Date {
        guard let components, let year = components.year, let month = components.month, let day = components.day,
              let date = calendar.date(from: DateComponents(year: year, month: month, day: day)) else {
            return now
        }
        return date
    }
}
