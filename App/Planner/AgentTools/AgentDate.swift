import Foundation
import Synchronization

/// A date an AI app gave: a whole day when it has no time, in the calendar's time zone unless it names one.
struct AgentDate: Equatable {
    let date: Date
    let hasTime: Bool

    init(_ text: String, calendar: Calendar) throws {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: " ", with: "T")
        if let day = Self.formatter(Self.dayFormat, calendar: calendar).date(from: text), Self.isSupported(day) {
            date = day
            hasTime = false
            return
        }
        let time = Self.timeFormats.lazy
            .compactMap { Self.formatter($0, calendar: calendar).date(from: text) }
            .first(where: Self.isSupported)
        guard let time else {
            throw AgentToolError.invalidArguments(
                "\"\(text)\" is not a valid date. Use yyyy-MM-dd or yyyy-MM-ddTHH:mm, optionally with a UTC offset."
            )
        }
        date = time
        hasTime = true
    }

    /// The end of a range that includes the whole day when there is no time.
    func inclusiveEnd(calendar: Calendar) -> Date {
        hasTime ? date : calendar.date(byAdding: .day, value: 1, to: date) ?? date
    }

    static func isSupported(_ date: Date) -> Bool {
        supportedDates.contains(date)
    }

    static func text(for date: Date, hasTime: Bool, calendar: Calendar) -> String {
        formatter(hasTime ? "yyyy-MM-dd'T'HH:mm:ssXXXXX" : dayFormat, calendar: calendar).string(from: date)
    }

    /// Years 1 to 9999, which calendar arithmetic and EventKit can take.
    private static let supportedDates = Date(timeIntervalSince1970: -62_135_596_800)
        ..< Date(timeIntervalSince1970: 253_402_300_800)
    private static let dayFormat = "yyyy-MM-dd"
    private static let timeFormats = ["HH:mm", "HH:mm:ss", "HH:mm:ss.SSS"].flatMap { time in
        ["yyyy-MM-dd'T'\(time)", "yyyy-MM-dd'T'\(time)XXXXX"]
    }

    private struct FormatterKey: Hashable {
        let format: String
        let timeZone: TimeZone
    }

    private static let formatters = Mutex<[FormatterKey: DateFormatter]>([:])

    private static func formatter(_ format: String, calendar: Calendar) -> DateFormatter {
        formatters.withLock { formatters in
            let key = FormatterKey(format: format, timeZone: calendar.timeZone)
            if let formatter = formatters[key] { return formatter }
            let formatter = makeFormatter(format, calendar: calendar)
            formatters[key] = formatter
            return formatter
        }
    }

    private static func makeFormatter(_ format: String, calendar: Calendar) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = FixedCalendars.gregorian(in: calendar.timeZone)
        formatter.timeZone = calendar.timeZone
        formatter.isLenient = false
        formatter.dateFormat = format
        return formatter
    }
}
