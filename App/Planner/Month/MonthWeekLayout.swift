import Foundation

/// A week's items as bars, each on one row for every day it covers, so an entry that runs over
/// several days draws as one bar.
public struct MonthWeekLayout: Sendable, Equatable {
    public struct Bar: Sendable, Hashable, Identifiable {
        public let entry: TimelineEntry
        public let firstDayIndex: Int
        public let lastDayIndex: Int
        public let row: Int
        public let continuesFromBefore: Bool
        public let continuesAfter: Bool

        public var id: String {
            "\(entry.id)#\(firstDayIndex)"
        }

        public var dayIndices: ClosedRange<Int> {
            firstDayIndex...lastDayIndex
        }
    }

    public let dayCount: Int
    public let bars: [Bar]

    public init(week: MonthWeek, buckets: MonthDayBuckets) {
        var spans: [String: Span] = [:]
        for (dayIndex, day) in week.days.enumerated() {
            for item in buckets.items(on: day) {
                if spans[item.id] == nil {
                    spans[item.id] = Span(
                        firstItem: item, lastItem: item, firstDayIndex: dayIndex, lastDayIndex: dayIndex
                    )
                } else {
                    spans[item.id]?.lastItem = item
                    spans[item.id]?.lastDayIndex = dayIndex
                }
            }
        }
        var occupiedDaysByRow: [Set<Int>] = []
        dayCount = week.days.count
        bars = spans.values.sorted(by: Span.placementOrder).map { span in
            let days = Set(span.firstDayIndex...span.lastDayIndex)
            let row = occupiedDaysByRow.firstIndex { $0.isDisjoint(with: days) } ?? occupiedDaysByRow.count
            if row == occupiedDaysByRow.count {
                occupiedDaysByRow.append(days)
            } else {
                occupiedDaysByRow[row].formUnion(days)
            }
            return Bar(
                entry: span.firstItem.entry,
                firstDayIndex: span.firstDayIndex,
                lastDayIndex: span.lastDayIndex,
                row: row,
                continuesFromBefore: span.firstItem.continuesFromPreviousDay,
                continuesAfter: span.lastItem.continuesToNextDay
            )
        }
    }

    private struct Span {
        var firstItem: MonthDayItem
        var lastItem: MonthDayItem
        var firstDayIndex: Int
        var lastDayIndex: Int

        /// Birthdays, then entries that run over days, take the top rows, as they do in a single day.
        static func placementOrder(_ lhs: Span, _ rhs: Span) -> Bool {
            let lhsRank = MonthDayBuckets.rank(of: lhs.firstItem)
            let rhsRank = MonthDayBuckets.rank(of: rhs.firstItem)
            if lhsRank != rhsRank { return lhsRank < rhsRank }
            if lhs.firstDayIndex != rhs.firstDayIndex { return lhs.firstDayIndex < rhs.firstDayIndex }
            if lhs.firstItem.continuesFromPreviousDay != rhs.firstItem.continuesFromPreviousDay {
                return lhs.firstItem.continuesFromPreviousDay
            }
            if lhs.lastDayIndex != rhs.lastDayIndex { return lhs.lastDayIndex > rhs.lastDayIndex }
            return MonthDayBuckets.displayOrder(lhs.firstItem, rhs.firstItem)
        }
    }
}
