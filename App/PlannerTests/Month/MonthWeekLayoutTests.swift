import Foundation
import Testing
@testable import Planner

struct MonthWeekLayoutTests {
    typealias Support = MonthTestSupport

    private let grid = Support.grid(2026, 10)

    private func layout(_ entries: [TimelineEntry]) -> MonthWeekLayout {
        MonthWeekLayout(week: grid.weeks[2], buckets: MonthDayBuckets(grid: grid, entries: entries))
    }

    private func allDay(_ id: String, from start: Int, to end: Int) -> TimelineEntry {
        TimelineTestSupport.entry(
            id, from: Support.date(2026, 10, start), to: Support.date(2026, 10, end), isAllDay: true, timeZone: nil
        )
    }

    private func timed(_ id: String, on day: Int, at hour: Int) -> TimelineEntry {
        TimelineTestSupport.entry(
            id, from: Support.date(2026, 10, day, hour), to: Support.date(2026, 10, day, hour + 1)
        )
    }

    @Test func multiDayEntryIsOneBarOnOneRow() throws {
        let bars = layout([allDay("trip", from: 13, to: 16), timed("lunch", on: 14, at: 12)]).bars
        let trip = try #require(bars.first { $0.entry.id == "trip" })
        #expect((trip.firstDayIndex, trip.lastDayIndex, trip.row) == (2, 4, 0))
        #expect(!trip.continuesFromBefore && !trip.continuesAfter)
        let lunch = try #require(bars.first { $0.entry.id == "lunch" })
        #expect((lunch.firstDayIndex, lunch.lastDayIndex, lunch.row) == (3, 3, 1))
    }

    @Test func barIsCutAtTheWeekAndContinues() throws {
        let bars = layout([allDay("trip", from: 9, to: 20)]).bars
        let trip = try #require(bars.first)
        #expect((trip.firstDayIndex, trip.lastDayIndex) == (0, 6))
        #expect(trip.continuesFromBefore && trip.continuesAfter)
    }

    @Test func barFromTheWeekBeforeStaysAboveOnesStartingThisWeek() {
        let bars = layout([allDay("offsite", from: 11, to: 14), allDay("trip", from: 9, to: 12)]).bars
        let rows = Dictionary(uniqueKeysWithValues: bars.map { ($0.entry.id, $0.row) })
        #expect(rows == ["trip": 0, "offsite": 1])
    }

    @Test func laterBarsReuseRowsThatHaveEnded() {
        let bars = layout([
            allDay("first", from: 11, to: 13), allDay("second", from: 12, to: 15), allDay("third", from: 13, to: 14)
        ]).bars
        let rows = Dictionary(uniqueKeysWithValues: bars.map { ($0.entry.id, $0.row) })
        #expect(rows == ["first": 0, "second": 1, "third": 0])
    }

    @Test func everythingShowsWhenItFits() {
        let visible = layout([allDay("trip", from: 13, to: 16), timed("lunch", on: 14, at: 12)])
            .visibleItems(capacity: 2)
        #expect(visible.bars.count == 2)
        #expect(visible.hiddenCountByDay.allSatisfy { $0 == 0 })
    }

    @Test func crowdedDayHidesItsLowerRowsAndCutsTheBarsOnThem() {
        let visible = layout([
            allDay("trip", from: 12, to: 15),
            allDay("offsite", from: 12, to: 15),
            timed("lunch", on: 13, at: 12)
        ]).visibleItems(capacity: 2)
        #expect(visible.hiddenCountByDay == [0, 0, 2, 0, 0, 0, 0])
        #expect(visible.moreRow == 1)
        let trip = visible.bars.filter { $0.entry.id == "trip" }
        #expect(trip.map(\.dayIndices) == [1...1, 3...3])
        #expect(trip[0].continuesAfter && trip[1].continuesFromBefore)
        #expect(Set(trip.map(\.id)).count == 2)
        #expect(visible.bars.filter { $0.entry.id == "offsite" }.map(\.dayIndices) == [1...3])
        #expect(!visible.bars.contains { $0.entry.id == "lunch" })
    }
}
