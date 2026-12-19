import Foundation
import Testing
@testable import Planner

@MainActor
struct ReminderIntentActionsTests {
    private let source: FakeCalendarDataSource
    private let actions: ReminderIntentActions

    init() throws {
        source = FakeCalendarDataSource(calendars: [
            Fixtures.plannerCalendar("list-1", kind: .reminder),
            Fixtures.plannerCalendar("list-2", kind: .reminder)
        ])
        let store = CalendarStore(source: source, visibilityStorage: try IntentTestSupport.visibilityStorage())
        actions = ReminderIntentActions(store: store, calendar: Fixtures.calendar)
    }

    @Test func createsAReminderInTheDefaultList() async throws {
        let reminder = try await actions.createReminder(NewReminderRequest(title: " Buy milk "))

        #expect(reminder.title == "Buy milk")
        #expect(reminder.listIdentifier == "list-1")
        #expect(reminder.dueDate == nil)
    }

    @Test func aMidnightDueDateMeansJustTheDay() async throws {
        let dayOnly = try await actions.createReminder(
            NewReminderRequest(title: "Pay rent", dueDate: Fixtures.date(2026, 11, 1))
        )
        let timed = try await actions.createReminder(
            NewReminderRequest(
                title: "Call mum", dueDate: Fixtures.date(2026, 11, 1, hour: 18), listIdentifier: "list-2"
            )
        )

        #expect(!dayOnly.hasDueTime)
        #expect(timed.hasDueTime)
        #expect(timed.listIdentifier == "list-2")
    }

    @Test func alertsAtTheDueTimeWhenAsked() async throws {
        let due = Fixtures.date(2026, 11, 1, hour: 23)
        let reminder = try await actions.createReminder(
            NewReminderRequest(title: "コンビニに寄る", dueDate: due, alertAtDueTime: true)
        )
        #expect(reminder.dueDate == due)
        #expect(reminder.hasDueTime)
        #expect(reminder.alarms == [.relative(0)])
    }

    @Test func checksWhichEventATimeRefersTo() {
        let now = Fixtures.date(2026, 11, 1, hour: 10).addingTimeInterval(1800)
        let review = Fixtures.event(local: "Design Review", start: Fixtures.date(2026, 11, 1, hour: 10))
        let sync = Fixtures.event(local: "Team Sync", start: now.addingTimeInterval(-900))
        let lunch = Fixtures.event(local: "Lunch", start: Fixtures.date(2026, 11, 1, hour: 12))
        let allDay = ArrivalFixtures.event("Holiday", start: Fixtures.date(2026, 11, 1), isAllDay: true)
        func reference(
            _ time: Date, _ events: [CalendarEvent], _ request: String = "今のイベントのあと"
        ) -> CurrentEvents.Reference {
            CurrentEvents.reference(for: time, among: events, at: now, request: request)
        }
        #expect(CurrentEvents.isHappening(review, at: now))
        #expect(!CurrentEvents.isHappening(review, at: review.endDate))
        #expect(!CurrentEvents.isHappening(allDay, at: now))
        #expect(reference(review.endDate, [review, lunch, allDay]) == .clear)
        #expect(reference(review.endDate, [review, review, lunch]) == .clear)
        #expect(reference(review.endDate, [review, sync, lunch]) == .choose([
            CurrentEvents.Option(title: "Design Review", time: review.endDate),
            CurrentEvents.Option(title: "Team Sync", time: sync.endDate)
        ]))
        #expect(reference(sync.startDate, [review, sync]) == .choose([
            CurrentEvents.Option(title: "Design Review", time: review.startDate),
            CurrentEvents.Option(title: "Team Sync", time: sync.startDate)
        ]))
        #expect(reference(sync.endDate, [review, sync], "after team sync ends") == .clear)
        #expect(reference(lunch.endDate, [review, lunch]) == .confirm(.init(title: "Lunch", time: lunch.endDate)))
        #expect(reference(lunch.startDate, [review, lunch], "10 minutes before lunch") == .clear)
        #expect(reference(lunch.endDate.addingTimeInterval(1800), [review, sync, lunch]) == .clear)
        #expect(reference(allDay.startDate, [allDay]) == .clear)
        let tomorrow = Fixtures.event(local: "Vendor Call", start: Fixtures.date(2026, 11, 2, hour: 11))
        #expect(reference(tomorrow.endDate, [review, tomorrow], "Lunch with Ken tomorrow at noon") == .clear)
    }

    @Test func refusesEmptyTitles() async {
        await #expect(throws: PlannerIntentError.emptyTitle) {
            try await actions.createReminder(NewReminderRequest(title: "  "))
        }
    }

    @Test func editsOnlyTheFieldsGiven() async throws {
        let created = try await actions.createReminder(NewReminderRequest(title: "Buy milk", notes: "Oat"))

        let edited = try await actions.editReminder(
            ReminderEntity(created), with: ReminderChanges(title: "Buy oat milk", listIdentifier: "list-2")
        )

        #expect(edited.title == "Buy oat milk")
        #expect(edited.listIdentifier == "list-2")
        #expect(edited.notes == "Oat")
    }

    @Test func marksRemindersDoneAndNotDone() async throws {
        let created = try await actions.createReminder(NewReminderRequest(title: "Water plants"))

        _ = try await actions.setCompleted(true, for: ReminderEntity(created))
        #expect(source.completedReminderIdentifiers[created.id] == true)
        _ = try await actions.setCompleted(false, for: ReminderEntity(created))
        #expect(source.completedReminderIdentifiers[created.id] == false)
    }

    @Test func deletesTheReminderAndReportsOnesThatAreGone() async throws {
        let created = try await actions.createReminder(NewReminderRequest(title: "Water plants"))

        try await actions.deleteReminder(ReminderEntity(created))

        #expect(source.storedReminders.isEmpty)
        await #expect(throws: PlannerIntentError.reminderNotFound) {
            try await actions.deleteReminder(ReminderEntity(created))
        }
    }
}
