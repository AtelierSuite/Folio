#if DEBUG && (targetEnvironment(simulator) || (ATELIER_SCREENSHOTS && os(macOS)))
import Foundation
import Planner
import Synchronization

nonisolated final class SchedulingTestSource: CalendarDataSource {
    private let events: Mutex<[CalendarEvent]>
    private let reminders = Mutex<[ReminderItem]>([])

    #if ATELIER_SCREENSHOTS
    init(screenshot: Void) {
        events = Mutex([])
    }
    #endif

    init?() {
        let defaults = UserDefaults.standard
        let count = defaults.integer(forKey: "SchedulingTestCount")
        let timestamp = defaults.double(forKey: "SchedulingTestTime")
        guard (0...2).contains(count), timestamp > 0, defaults.object(forKey: "SchedulingTestCount") != nil
        else { return nil }
        let now = Date(timeIntervalSince1970: timestamp)
        let upcoming = defaults.string(forKey: "SchedulingTestUpcoming") ?? "Lunch with Aiko|Budget Check"
        let titles = ["Design Review", "Team Sync"].prefix(count) + upcoming.split(separator: "|").map(String.init)
        events = Mutex(titles.enumerated().map { index, title in
            let offset = index < count ? index * 300 - 600 : (index - count + 1) * 5400
            let start = now.addingTimeInterval(TimeInterval(offset))
            let reference = CalendarItemReference(
                externalIdentifier: nil, localIdentifier: title, calendarIdentifier: "events",
                title: title, startDate: start
            )
            return CalendarEvent(
                reference: reference, calendarIdentifier: "events", title: title,
                startDate: start, endDate: start.addingTimeInterval(1800)
            )
        })
    }

    func authorizationStatus(for kind: CalendarItemKind) -> CalendarAuthorizationStatus { .fullAccess }
    func requestFullAccess(to kind: CalendarItemKind) async throws -> Bool { true }
    func changes() -> AsyncStream<Void> { AsyncStream { $0.finish() } }
    func defaultEventCalendarIdentifier() -> String? { "events" }
    func defaultReminderListIdentifier() -> String? { "reminders" }

    func calendars(for kind: CalendarItemKind) -> [PlannerCalendar] {
        let identifier = kind == .event ? "events" : "reminders"
        return [PlannerCalendar(
            id: identifier, title: identifier, kind: kind, color: .gray, sourceIdentifier: "test",
            sourceTitle: "Test", sourceType: .local, isReadOnly: false
        )]
    }

    @concurrent func events(in interval: DateInterval) async -> [CalendarEvent] {
        events.withLock { $0.filter { $0.overlaps(interval) } }
    }

    @concurrent func createReminder(_ draft: ReminderDraft) async throws -> String {
        let identifier = UUID().uuidString
        let reference = CalendarItemReference(
            externalIdentifier: nil, localIdentifier: identifier, calendarIdentifier: draft.listIdentifier,
            title: draft.title
        )
        let item = ReminderItem(reference: reference, listIdentifier: draft.listIdentifier, title: draft.title)
        reminders.withLock { $0.append(item.applying(draft)) }
        return identifier
    }

    @concurrent func incompleteReminders() async -> [ReminderItem] { reminders.withLock { $0 } }
    @concurrent func reminders(completedIn interval: DateInterval) async -> [ReminderItem] {
        await incompleteReminders()
    }
    @concurrent func completedReminders(in interval: DateInterval) async -> [ReminderItem] { [] }
    @concurrent func setCompleted(_ isCompleted: Bool, reminderIdentifier: String) async throws {
        throw CalendarDataSourceError.readOnly
    }
    @concurrent func updateReminder(identifier: String, with draft: ReminderDraft) async throws {
        throw CalendarDataSourceError.readOnly
    }
    @concurrent func deleteReminder(identifier: String) async throws { throw CalendarDataSourceError.readOnly }
    @concurrent func createReminderList(_ draft: ReminderListDraft) async throws -> String {
        throw CalendarDataSourceError.readOnly
    }
    @concurrent func eventDraft(for reference: CalendarItemReference) async throws -> EventDraft {
        throw CalendarDataSourceError.itemNotFound
    }
    @concurrent func firstOccurrence(of reference: CalendarItemReference) async throws -> CalendarEvent {
        throw CalendarDataSourceError.itemNotFound
    }
    @concurrent func createEvent(_ draft: EventDraft) async throws -> CalendarItemReference {
        let reference = CalendarItemReference(
            externalIdentifier: nil, localIdentifier: UUID().uuidString, calendarIdentifier: "events",
            title: draft.title, startDate: draft.startDate
        )
        let event = CalendarEvent(
            reference: reference, calendarIdentifier: "events", title: draft.title,
            startDate: draft.startDate, endDate: draft.endDate
        )
        events.withLock { $0.append(event) }
        return reference
    }
    @concurrent func updateEvent(
        _ reference: CalendarItemReference, with draft: EventDraft, span: EventEditSpan
    ) async throws -> CalendarItemReference { throw CalendarDataSourceError.readOnly }
    @concurrent func deleteEvent(_ reference: CalendarItemReference, span: EventEditSpan) async throws {
        throw CalendarDataSourceError.readOnly
    }
}
#endif
