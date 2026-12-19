#if DEBUG && targetEnvironment(simulator)
import Foundation
import Planner
import Synchronization

nonisolated final class SchedulingTestSource: CalendarDataSource {
    private let events: [CalendarEvent]
    private let reminders = Mutex<[ReminderItem]>([])

    init?() {
        let defaults = UserDefaults.standard
        let count = defaults.integer(forKey: "SchedulingTestCount")
        let timestamp = defaults.double(forKey: "SchedulingTestTime")
        guard (1...2).contains(count), timestamp > 0 else { return nil }
        let now = Date(timeIntervalSince1970: timestamp)
        events = ["Design Review", "Team Sync"].prefix(count).enumerated().map { index, title in
            let start = now.addingTimeInterval(TimeInterval(index * 300 - 600))
            let reference = CalendarItemReference(
                externalIdentifier: nil, localIdentifier: title, calendarIdentifier: "events",
                title: title, startDate: start
            )
            return CalendarEvent(
                reference: reference, calendarIdentifier: "events", title: title,
                startDate: start, endDate: start.addingTimeInterval(1800)
            )
        }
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
        events.filter { $0.overlaps(interval) }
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
        throw CalendarDataSourceError.readOnly
    }
    @concurrent func updateEvent(
        _ reference: CalendarItemReference, with draft: EventDraft, span: EventEditSpan
    ) async throws -> CalendarItemReference { throw CalendarDataSourceError.readOnly }
    @concurrent func deleteEvent(_ reference: CalendarItemReference, span: EventEditSpan) async throws {
        throw CalendarDataSourceError.readOnly
    }
}
#endif
