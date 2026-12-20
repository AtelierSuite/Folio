import Foundation
import Testing
@testable import Planner

struct WeekdayMentionTests {
    private let calendar = Fixtures.calendar
    private let saturday = Fixtures.date(2026, 12, 19, hour: 10)

    private func day(_ text: String, locale: String = "en_US") -> Date? {
        WeekdayMention.resolve(in: text, now: saturday, calendar: calendar, locale: Locale(identifier: locale))?.date
    }

    @Test func resolvesTheNextNamedWeekday() {
        #expect(day("Dentist appointment Monday 3pm") == Fixtures.date(2026, 12, 21))
        #expect(day("金曜の10時にチーム会議", locale: "ja_JP") == Fixtures.date(2026, 12, 25))
        #expect(day("周三晚上7点吃晚饭", locale: "zh_Hans_CN") == Fixtures.date(2026, 12, 23))
        #expect(day("Dîner mercredi à 19h", locale: "fr_FR") == Fixtures.date(2026, 12, 23))
    }

    @Test func leavesOtherRequestsToTheModel() {
        #expect(day("Lunch tomorrow at noon") == nil)
        #expect(day("Gym on Monday and Friday") == nil)
        #expect(day("Brunch Saturday 11am") == nil)
        #expect(day("今週一番大事な会議", locale: "ja_JP") == nil)
    }
}
