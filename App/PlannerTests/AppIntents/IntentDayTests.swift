import Foundation
import Testing
@testable import Planner

struct IntentDayTests {
    @Test func readsTheDayInThePersonsTimeZone() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
        let components = DateComponents(timeZone: .gmt, year: 2026, month: 12, day: 11, hour: 0)

        let date = IntentDay.date(from: components, calendar: calendar)

        #expect(calendar.dateComponents([.year, .month, .day, .hour], from: date)
            == DateComponents(year: 2026, month: 12, day: 11, hour: 0))
    }

    @Test func usesNowWithoutAFullDate() {
        let now = Date(timeIntervalSince1970: 1_000_000)

        #expect(IntentDay.date(from: nil, now: now) == now)
        #expect(IntentDay.date(from: DateComponents(month: 12, day: 11), now: now) == now)
    }
}
