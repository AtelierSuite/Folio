import Foundation
import Testing
@testable import Planner

struct RecapPlanTests {
    private let thursday = Fixtures.date(2026, 10, 29)

    private func plan(
        trigger: RecapTrigger = .time,
        minutes: Int = 21 * 60,
        earliest: Int = 17 * 60,
        days: RecapDays = .everyDay
    ) -> RecapPlan {
        RecapPlan(
            trigger: trigger,
            minutes: minutes,
            earliestMinutes: earliest,
            days: days,
            workdays: [2, 3, 4, 5, 6],
            calendar: Fixtures.calendar
        )
    }

    @Test func upcomingTimesIncludeTodayUntilItPasses() {
        let morning = Fixtures.date(2026, 10, 29, hour: 8)
        let night = Fixtures.date(2026, 10, 29, hour: 22)

        #expect(plan().upcomingFireDates(after: morning) == [
            Fixtures.date(2026, 10, 29, hour: 21), Fixtures.date(2026, 10, 30, hour: 21)
        ])
        #expect(plan().upcomingFireDates(after: night) == [Fixtures.date(2026, 10, 30, hour: 21)])
    }

    @Test func workdaysSkipTheWeekend() {
        let friday = Fixtures.date(2026, 10, 30, hour: 8)

        #expect(plan(days: .workdays).upcomingFireDates(after: friday) == [Fixtures.date(2026, 10, 30, hour: 21)])
        #expect(plan(days: .workdays).isRecapDay(Fixtures.date(2026, 10, 31)) == false)
    }

    @Test func arrivalsCountOnlyBetweenTheEarliestAndLatestTimes() {
        let arrival = plan(trigger: .arrival)

        #expect(arrival.acceptsArrival(at: Fixtures.date(2026, 10, 29, hour: 12)) == false)
        #expect(arrival.acceptsArrival(at: Fixtures.date(2026, 10, 29, hour: 18)) == true)
        #expect(arrival.acceptsArrival(at: Fixtures.date(2026, 10, 29, hour: 21)) == false)
        #expect(plan(trigger: .time).acceptsArrival(at: Fixtures.date(2026, 10, 29, hour: 18)) == false)
    }

    @Test func anEarliestTimeAfterTheLatestLeavesNoArrivalWindow() {
        #expect(plan(trigger: .arrival, minutes: 17 * 60, earliest: 18 * 60).arrivalWindow(on: thursday) == nil)
    }

    @Test func theRecapIsDueFromItsTimeOrTheEarliestArrival() {
        #expect(plan().isDue(at: Fixtures.date(2026, 10, 29, hour: 18)) == false)
        #expect(plan().isDue(at: Fixtures.date(2026, 10, 29, hour: 21)) == true)
        #expect(plan(trigger: .arrival).isDue(at: Fixtures.date(2026, 10, 29, hour: 18)) == true)
    }

    @Test(arguments: [(3, 8), (11, 1)])
    func theTimeHoldsOnDaylightSavingDays(month: Int, day: Int) throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
        let date = try #require(calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: 12)))
        var plan = plan()
        plan.calendar = calendar

        let fireDate = try #require(plan.fireDate(on: date))

        #expect(calendar.component(.hour, from: fireDate) == 21)
        #expect(calendar.component(.minute, from: fireDate) == 0)
    }
}
