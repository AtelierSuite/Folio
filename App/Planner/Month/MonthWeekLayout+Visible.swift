import Foundation

extension MonthWeekLayout {
    public struct VisibleItems: Sendable, Equatable {
        public let bars: [Bar]
        public let hiddenCountByDay: [Int]
        public let moreRow: Int
    }

    /// What fits in `capacity` rows a day. A day with more than that gives its last row to the
    /// "+N more" label, and a bar is cut where it crosses such a day below the rows it shows.
    public func visibleItems(capacity: Int) -> VisibleItems {
        let capacity = max(capacity, 0)
        var rowCountByDay = [Int](repeating: 0, count: dayCount)
        for bar in bars {
            for dayIndex in bar.dayIndices {
                rowCountByDay[dayIndex] = max(rowCountByDay[dayIndex], bar.row + 1)
            }
        }
        let shownRowsByDay = rowCountByDay.map { $0 <= capacity ? capacity : max(capacity - 1, 0) }
        var hiddenCountByDay = [Int](repeating: 0, count: dayCount)
        var visibleBars: [Bar] = []
        for bar in bars {
            var runStart: Int?
            for dayIndex in bar.dayIndices {
                if bar.row < shownRowsByDay[dayIndex] {
                    runStart = runStart ?? dayIndex
                } else {
                    hiddenCountByDay[dayIndex] += 1
                    if let start = runStart {
                        visibleBars.append(bar.cut(to: start...(dayIndex - 1)))
                        runStart = nil
                    }
                }
            }
            if let start = runStart {
                visibleBars.append(bar.cut(to: start...bar.lastDayIndex))
            }
        }
        return VisibleItems(bars: visibleBars, hiddenCountByDay: hiddenCountByDay, moreRow: max(capacity - 1, 0))
    }
}

extension MonthWeekLayout.Bar {
    fileprivate func cut(to dayIndices: ClosedRange<Int>) -> MonthWeekLayout.Bar {
        MonthWeekLayout.Bar(
            entry: entry,
            firstDayIndex: dayIndices.lowerBound,
            lastDayIndex: dayIndices.upperBound,
            row: row,
            continuesFromBefore: continuesFromBefore || dayIndices.lowerBound > firstDayIndex,
            continuesAfter: continuesAfter || dayIndices.upperBound < lastDayIndex
        )
    }
}
