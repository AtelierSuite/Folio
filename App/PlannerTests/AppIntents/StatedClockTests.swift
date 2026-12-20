import Foundation
import Testing
@testable import Planner

struct StatedClockTests {
    private func time(_ hour: Int, _ minute: Int) -> Date {
        Fixtures.date(2026, 11, 1, hour: hour).addingTimeInterval(TimeInterval(minute * 60))
    }

    @Test func respectsExplicitClockPeriods() {
        for (request, expected) in [
            ("11:50pm", 23), ("11:50 AM", 11), ("23:50", 23), ("００：５０", 0),
            ("12:50 a.m.", 0), ("12:50 PM", 12)
        ] {
            let result = StatedClock.start(
                in: request, proposed: time(11, 50), end: nil, calendar: Fixtures.calendar
            )
            #expect(result == time(expected, 50))
        }
    }

    @Test func preservesTheChosenStartWhenOtherNumbersCouldBeTimes() {
        let proposed = time(20, 0)
        for request in ["Watch a 1:15 video at 8pm", "Meeting from 8pm to 9:30"] {
            let result = StatedClock.start(in: request, proposed: proposed, end: nil, calendar: Fixtures.calendar)
            #expect(result == proposed)
        }
    }

    @Test func distinguishesRangeEndpoints() {
        for request in ["9 to 10:30", "9:00 to 10:30"] {
            let result = StatedClock.start(
                in: request, proposed: time(9, 0), end: time(10, 30), calendar: Fixtures.calendar
            )
            #expect(result == time(9, 0))
        }
    }
}
