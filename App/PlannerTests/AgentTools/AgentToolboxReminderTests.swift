import Foundation
import Testing
@testable import Planner

@MainActor
struct AgentToolboxReminderTests {
    @Test func createsFiltersCompletesAndDeletes() async throws {
        let fixture = try await AgentToolboxFixture()
        let rent = try await fixture.call(.createReminder, ["title": "Pay rent", "due": "2026-11-01"])
        _ = try await fixture.call(
            .createReminder, ["title": "Call mum", "due": "2026-11-02T18:00", "list_id": "list-2"]
        )
        _ = try await fixture.call(.createReminder, ["title": "Read more"])
        #expect(rent["due"] as? String == "2026-11-01")

        #expect(try await fixture.titles(.listReminders, ["due_by": "2026-11-01"]) == ["Pay rent"])
        #expect(try await fixture.titles(.listReminders, ["list_id": "list-2"]) == ["Call mum"])
        #expect(try await fixture.titles(.listReminders, ["query": "read"]) == ["Read more"])

        let identifier = try #require(rent["id"] as? String)
        _ = try await fixture.call(.completeReminder, ["reminder_id": identifier])
        #expect(Array(fixture.source.completedReminderIdentifiers.values) == [true])
        _ = try await fixture.call(.deleteReminder, ["reminder_id": identifier])
        #expect(try await fixture.titles(.listReminders) == ["Call mum", "Read more"])
    }

    @Test func midnightIsATimeWhenItIsGiven() async throws {
        let fixture = try await AgentToolboxFixture()
        let created = try await fixture.call(.createReminder, ["title": "Call", "due": "2026-11-02T18:00"])
        let identifier = try #require(created["id"] as? String)

        let midnight = try await fixture.call(
            .updateReminder, ["reminder_id": identifier, "due": "2026-11-03T00:00"]
        )
        #expect(midnight["due"] as? String == "2026-11-03T00:00:00Z")
        #expect(fixture.source.storedReminders.first?.hasDueTime == true)
        #expect(fixture.source.storedReminders.first?.alarms == [.relative(0)])

        let day = try await fixture.call(.updateReminder, ["reminder_id": identifier, "due": "2026-11-04"])
        #expect(day["due"] as? String == "2026-11-04")
    }
}
