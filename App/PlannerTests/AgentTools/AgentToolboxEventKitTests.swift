import EventKit
import Foundation
import Testing
@testable import Planner

/// Runs against the real event store and skips without calendar and reminders access. Run it hosted in the
/// app after granting the app access, as described in `EventKitEventWritingTests`.
@MainActor
@Suite(.serialized, .enabled(if: [EKEntityType.event, .reminder].allSatisfy {
    EKEventStore.authorizationStatus(for: $0) == .fullAccess
}))
struct AgentToolboxEventKitTests {
    private let eventStore = EventKitDataSource.shared.eventStore

    private func withTemporaryCalendar(
        for type: EKEntityType, _ body: (AgentToolboxCaller, EKCalendar) async throws -> Void
    ) async throws {
        let calendar = EKCalendar(for: type, eventStore: eventStore)
        calendar.title = "Folio Tests \(UUID().uuidString)"
        calendar.source = try #require(eventStore.sources.first { $0.sourceType == .local })
        try eventStore.saveCalendar(calendar, commit: true)
        defer { try? eventStore.removeCalendar(calendar, commit: true) }
        let directory = try TemporaryDirectory()
        let visibilityStorage = try IntentTestSupport.visibilityStorage()
        let caller = AgentToolboxCaller(toolbox: AgentToolbox(
            calendarStore: CalendarStore(source: EventKitDataSource.shared, visibilityStorage: visibilityStorage),
            notesLibrary: NotesLibrary(settings: try .usingFolder(directory.makeSubdirectory("Vault"))),
            visibilityStorage: visibilityStorage
        ))
        try await body(caller, calendar)
    }

    private func addDailySeries(to calendar: EKCalendar) throws {
        let event = EKEvent(eventStore: eventStore)
        event.title = "Standup"
        event.calendar = calendar
        event.startDate = Calendar.current.date(from: DateComponents(year: 2027, month: 1, day: 11, hour: 10))
        event.endDate = event.startDate.addingTimeInterval(3600)
        event.addRecurrenceRule(EKRecurrenceRule(
            recurrenceWith: .daily, interval: 1, end: EKRecurrenceEnd(occurrenceCount: 5)
        ))
        try eventStore.save(event, span: .futureEvents, commit: true)
    }

    private func series(_ caller: AgentToolboxCaller, in calendar: EKCalendar) async throws -> [[String: Any]] {
        try #require(try await caller.call(.listEvents, [
            "calendar_id": calendar.calendarIdentifier, "start": "2027-01-11", "end": "2027-01-20"
        ])["items"] as? [[String: Any]])
    }

    @Test func changesAndDeletesOnlyTheGivenOccurrence() async throws {
        try await withTemporaryCalendar(for: .event) { caller, calendar in
            try addDailySeries(to: calendar)
            let events = try await series(caller, in: calendar)
            #expect(events.count == 5)

            let updated = try await caller.call(.updateEvent, [
                "event_id": try #require(events[1]["id"]), "title": "Moved", "start": "2027-01-12T15:00"
            ])
            _ = try await caller.call(.deleteEvent, ["event_id": try #require(events[3]["id"])])

            let left = try await series(caller, in: calendar)
            #expect(left.compactMap { $0["title"] as? String } == ["Standup", "Moved", "Standup", "Standup"])
            #expect(left.compactMap { ($0["start"] as? String)?.prefix(16) } == [
                "2027-01-11T10:00", "2027-01-12T15:00", "2027-01-13T10:00", "2027-01-15T10:00"
            ])
            _ = try await caller.call(.deleteEvent, ["event_id": try #require(updated["id"])])
            #expect(try await series(caller, in: calendar).count == 3)
        }
    }

    @Test func createsMovesAndDeletesAnEvent() async throws {
        try await withTemporaryCalendar(for: .event) { caller, calendar in
            let created = try await caller.call(.createEvent, [
                "title": "Trip", "start": "2027-01-11", "end": "2027-01-13", "calendar_id": calendar.calendarIdentifier
            ])
            let moved = try await caller.call(
                .updateEvent, ["event_id": try #require(created["id"]), "start": "2027-01-15"]
            )
            #expect(moved["start"] as? String == "2027-01-15")
            #expect(moved["end"] as? String == "2027-01-17")

            _ = try await caller.call(.deleteEvent, ["event_id": try #require(moved["id"])])
            #expect(try await series(caller, in: calendar).isEmpty)
        }
    }

    @Test func createsChangesCompletesAndDeletesAReminder() async throws {
        try await withTemporaryCalendar(for: .reminder) { caller, list in
            let created = try await caller.call(.createReminder, [
                "title": "Call", "due": "2027-01-11T09:00", "list_id": list.calendarIdentifier
            ])
            let identifier = try #require(created["id"])

            let updated = try await caller.call(
                .updateReminder, ["reminder_id": identifier, "due": "2027-01-12T00:00"]
            )
            #expect((updated["due"] as? String)?.hasPrefix("2027-01-12T00:00") == true)
            #expect(try await caller.call(
                .completeReminder, ["reminder_id": identifier]
            )["is_completed"] as? Bool == true)

            _ = try await caller.call(.deleteReminder, ["reminder_id": identifier])
            await #expect(throws: PlannerIntentError.reminderNotFound) {
                _ = try await caller.call(.updateReminder, ["reminder_id": identifier, "title": "Gone"])
            }
        }
    }
}
