import Foundation
import Testing
@testable import Planner

struct ReminderActivityPlanTests {
    private let now = NotificationFixtures.now

    private func reminder(_ minute: Int) -> ReminderItem {
        NotificationFixtures.reminder("task-\(minute)", due: now.addingTimeInterval(Double(minute * 60)))
    }

    @Test func anchorsWindowAtFirstDueTimeAndPreservesIndividualAlerts() {
        let reminders = [31, 16, 10, 1].map(reminder)
        let plan = ReminderActivityPlan(reminders: reminders, now: now, activeStarts: [])
        #expect(plan.groups.map { $0.entries.map(\.id) } == [["task-1", "task-10", "task-16"], ["task-31"]])
        let alerts = NotificationPlanner().plan(events: [], reminders: reminders, after: now, budget: 10)
        #expect(alerts.map(\.fireDate) == plan.groups.flatMap { $0.entries.map(\.due) })
    }

    @Test func skipsCompletedUntimedOverdueAndEarlyOnlyReminders() {
        let reminders = [
            reminder(-1), NotificationFixtures.reminder("all-day", due: now, hasDueTime: false),
            NotificationFixtures.reminder("done", due: reminder(1).dueDate, isCompleted: true),
            NotificationFixtures.reminder("early", due: reminder(20).dueDate, alarms: [.relative(offset: -300)])
        ]
        #expect(ReminderActivityPlan(reminders: reminders, now: now, activeStarts: []).groups.isEmpty)
    }

    @Test func completedAnchorKeepsRemainingMembersAndMovedTaskRegroups() {
        let start = now.addingTimeInterval(-300)
        let plan = ReminderActivityPlan(reminders: [reminder(-1), reminder(10), reminder(11)],
                                        now: now, activeStarts: [start])
        #expect(plan.groups.map(\.start) == [start, now.addingTimeInterval(660)])
        #expect(plan.groups.first?.entries.count == 2)
        #expect(ReminderActivityPlan(reminders: [], now: now, activeStarts: [start]).groups.isEmpty)
    }

    @Test func singleLineTitlesPreserveGraphemesAndFitActivityPayload() throws {
        let title = "  Buy\ncoffee\tbeans  "
        #expect(ReminderActivityPlan.Entry.displayTitle(title) == "Buy coffee beans")
        let family = "👩‍👩‍👧‍👦"
        let longTitle = String(repeating: family, count: 100)
        let reminders = (1...4).map { index in
            NotificationFixtures.reminder("id-\(index)", due: reminder(index).dueDate, title: longTitle)
        }
        let plan = ReminderActivityPlan(reminders: reminders, now: now, activeStarts: [])
        let group = try #require(plan.groups.first)
        #expect(group.entries.count == 3)
        #expect(group.overflow == 1)
        for entry in group.entries {
            #expect(entry.title.utf8.count <= 360)
            #expect(entry.title.hasSuffix(family + "…"))
        }
        let payload = try JSONEncoder().encode(group)
        #expect(payload.count < 4096)
    }

    @Test func boundsPresentationAndReservesCountdownCapacity() {
        let reminders = [1, 2, 3, 4, 5, 30, 60, 90, 120].map(reminder)
        let plan = ReminderActivityPlan(reminders: reminders, now: now, activeStarts: [])
        #expect(plan.groups.count == 4)
        #expect(plan.groups.first?.overflow == 2)
        #expect(plan.groups.last?.start == reminder(90).dueDate)
    }
}
