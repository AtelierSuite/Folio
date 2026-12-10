import Foundation
import Testing
@testable import Planner

struct EntityTransferTests {
    @Test func eventsShareTheirDetailsAsText() {
        let event = IntentTestSupport.event(
            "Dentist", start: Fixtures.date(2026, 11, 2, hour: 15), location: "Clinic", notes: "Bring forms"
        )

        let lines = EventEntity(event).plainTextSummary.split(separator: "\n").map(String.init)

        #expect(lines.first == "Dentist")
        #expect(lines.contains("Clinic"))
        #expect(lines.last == "Bring forms")
    }

    @Test func remindersAndNotesShareTheirText() {
        let reminder = Fixtures.reminder(local: "Pay rent", due: nil)
        let note = NoteEntity(
            id: "Plan.md", url: URL(filePath: "/tmp/Plan.md"), title: "Plan", plainText: "Ship it", modifiedDate: .now
        )

        #expect(ReminderEntity(reminder).plainTextSummary == "Pay rent")
        #expect(note.transferText == "Plan\n\nShip it")
    }

    @Test func agendasShareTheirEventsAndRemindersAsText() {
        let day = Fixtures.date(2026, 11, 2, hour: 12)
        let briefing = AgendaBriefing(
            events: [
                CalendarEvent(
                    reference: Fixtures.reference(external: "holiday", local: "holiday", title: "Holiday"),
                    calendarIdentifier: "work",
                    title: "Holiday",
                    startDate: Fixtures.date(2026, 11, 2),
                    endDate: Fixtures.date(2026, 11, 3),
                    isAllDay: true
                ),
                IntentTestSupport.event("Dentist", start: Fixtures.date(2026, 11, 2, hour: 15))
            ],
            reminders: [Fixtures.reminder(local: "Pay rent", due: Fixtures.date(2026, 11, 2))],
            dialog: ""
        )

        let lines = AgendaEntity(day: day, briefing: briefing).plainTextSummary.split(separator: "\n")

        #expect(lines.count == 4)
        #expect(lines[1].hasSuffix(" Holiday") && !lines[1].contains("2026"))
        #expect(lines[2].hasPrefix("- ") && lines[2].hasSuffix(" Dentist"))
        #expect(lines[3] == "- [ ] Pay rent")
    }
}

struct IntentDateTextTests {
    @Test func todaysRangesLeaveOutTheDate() {
        let start = Fixtures.date(2026, 10, 29, hour: 9)
        let today = IntentDateText.timeRange(
            from: start, to: start.addingTimeInterval(3600), isAllDay: false,
            now: Fixtures.date(2026, 10, 29, hour: 8), calendar: Fixtures.calendar
        )
        let tomorrow = IntentDateText.timeRange(
            from: start, to: start.addingTimeInterval(3600), isAllDay: false,
            now: Fixtures.date(2026, 10, 28, hour: 8), calendar: Fixtures.calendar
        )

        #expect(today.count < tomorrow.count)
        #expect(!today.contains("2026"))
        #expect(tomorrow.contains("2026"))
    }
}
