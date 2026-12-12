import Foundation

/// `folio://` links for calendar destinations, used by widgets and controls:
/// `folio://day/2026-10-29`, `folio://event/<id>?calendar=…&start=…`, `folio://new/event|reminder|note`
/// `folio://new/event?start=…&end=…` and `folio://recap` or `folio://recap/2026-10-29`.
public enum CalendarDeepLink {
    static let scheme = "folio"

    public static func url(forDay date: Date, calendar: Calendar = .current) -> URL {
        makeURL(host: "day", path: "/\(dayPath(for: date, calendar: calendar))")
    }

    public static func url(for event: CalendarEvent) -> URL {
        url(forEvent: event.reference, startingAt: event.startDate)
    }

    public static func url(forEvent reference: CalendarItemReference, startingAt startDate: Date) -> URL {
        var queryItems = [
            URLQueryItem(name: "calendar", value: reference.calendarIdentifier),
            URLQueryItem(name: "title", value: reference.title),
            URLQueryItem(name: "start", value: timestamp(startDate))
        ]
        if let externalIdentifier = reference.externalIdentifier {
            queryItems.append(URLQueryItem(name: "external", value: externalIdentifier))
        }
        if let occurrenceDate = reference.occurrenceDate {
            queryItems.append(URLQueryItem(name: "occurrence", value: timestamp(occurrenceDate)))
        }
        return makeURL(host: "event", path: "/\(reference.localIdentifier)", queryItems: queryItems)
    }

    public static func url(forNew kind: NewItemKind) -> URL {
        makeURL(host: "new", path: "/\(kind.rawValue)")
    }

    public static func url(forNewEventIn interval: DateInterval) -> URL {
        makeURL(host: "new", path: "/\(NewItemKind.event.rawValue)", queryItems: [
            URLQueryItem(name: "start", value: timestamp(interval.start)),
            URLQueryItem(name: "end", value: timestamp(interval.end))
        ])
    }

    public static func url(forRecapOn date: Date, calendar: Calendar = .current) -> URL {
        makeURL(host: "recap", path: "/\(dayPath(for: date, calendar: calendar))")
    }

    public static func destination(from url: URL, calendar: Calendar = .current) -> AppDestination? {
        guard url.scheme?.lowercased() == scheme,
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        let pathValue = String(components.path.dropFirst())
        switch components.host?.lowercased() {
        case "day":
            return day(from: pathValue, calendar: calendar).map { .calendarDay($0) }
        case "event":
            return eventDestination(localIdentifier: pathValue, queryItems: components.queryItems ?? [])
        case "new":
            return newItemDestination(kind: pathValue.lowercased(), queryItems: components.queryItems ?? [])
        case "recap":
            return pathValue.isEmpty ? .recap(.now) : day(from: pathValue, calendar: calendar).map { .recap($0) }
        default:
            return nil
        }
    }

    private static func newItemDestination(kind: String, queryItems: [URLQueryItem]) -> AppDestination? {
        let dates = ["start", "end"].map { name in
            queryItems.first { $0.name == name }?.value.flatMap(date(fromTimestamp:))
        }
        if let start = dates[0], let end = dates[1], kind == NewItemKind.event.rawValue, start <= end {
            return .newEventInInterval(DateInterval(start: start, end: end))
        }
        return NewItemKind(rawValue: kind)?.destination
    }

    private static func eventDestination(localIdentifier: String, queryItems: [URLQueryItem]) -> AppDestination? {
        func value(_ name: String) -> String? {
            queryItems.first { $0.name == name }?.value
        }
        guard !localIdentifier.isEmpty, let start = value("start").flatMap(date(fromTimestamp:)) else { return nil }
        let reference = CalendarItemReference(
            externalIdentifier: value("external"),
            localIdentifier: localIdentifier,
            calendarIdentifier: value("calendar") ?? "",
            occurrenceDate: value("occurrence").flatMap(date(fromTimestamp:)),
            title: value("title") ?? "",
            startDate: start
        )
        return .calendarDay(start, item: reference)
    }

    private static func dayPath(for date: Date, calendar: Calendar) -> String {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", components.year ?? 0, components.month ?? 0, components.day ?? 0)
    }

    private static func day(from value: String, calendar: Calendar) -> Date? {
        let parts = value.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    private static func makeURL(host: String, path: String, queryItems: [URLQueryItem] = []) -> URL {
        var components = URLComponents()
        components.scheme = scheme
        components.host = host
        components.path = path
        components.queryItems = queryItems.isEmpty ? nil : queryItems
        return components.url ?? URL(string: "\(scheme)://")!
    }

    private static func timestamp(_ date: Date) -> String {
        String(Int(date.timeIntervalSince1970.rounded()))
    }

    private static func date(fromTimestamp value: String) -> Date? {
        TimeInterval(value).map(Date.init(timeIntervalSince1970:))
    }
}
