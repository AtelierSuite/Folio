import Foundation

extension TimelineLayout {
    /// The part of the layout on `dayRange`, with day indices counted from its first day. Timed
    /// columns are solved per day, so they carry over as they are; all-day lanes are packed again
    /// so a page doesn't keep empty lanes left by items on other pages.
    public func page(_ dayRange: Range<Int>) -> TimelineLayout {
        let range = dayRange.clamped(to: 0..<days.count)
        let pageDays = TimelineDays(intervals: Array(days.intervals[range]), calendar: days.calendar)
        var timed: [TimelineTimedPlacement] = []
        for dayIndex in range {
            let shiftedDay = dayIndex - range.lowerBound
            for placement in timedByDay[dayIndex] {
                timed.append(placement.movedToDay(shiftedDay))
            }
        }
        let shownAllDay = allDayPlacements(overlapping: range)
        let clipped = shownAllDay.map { placement in
            TimelineLaneSolver.Item(
                firstDayIndex: max(placement.firstDayIndex, range.lowerBound) - range.lowerBound,
                lastDayIndex: min(placement.lastDayIndex, range.upperBound - 1) - range.lowerBound
            )
        }
        let lanes = TimelineLaneSolver.lanes(for: clipped)
        let allDay = zip(shownAllDay, zip(clipped, lanes)).map { placement, clippedLane in
            let (item, lane) = clippedLane
            return TimelineAllDayPlacement(
                entry: placement.entry,
                firstDayIndex: item.firstDayIndex,
                lastDayIndex: item.lastDayIndex,
                lane: lane,
                continuesFromBefore: placement.continuesFromBefore || placement.firstDayIndex < range.lowerBound,
                continuesAfter: placement.continuesAfter || placement.lastDayIndex >= range.upperBound
            )
        }
        .sorted { ($0.lane, $0.firstDayIndex) < ($1.lane, $1.firstDayIndex) }
        return TimelineLayout(days: pageDays, timedPlacements: timed, allDayPlacements: allDay)
    }

    public func allDayLanes(in dayRange: Range<Int>) -> [Int] {
        let range = dayRange.clamped(to: 0..<days.count)
        return Set(allDayPlacements(overlapping: range).map(\.lane)).sorted()
    }

    /// The all-day placements on `dayRange`, with day indices counted from its first day. They keep
    /// their place among `lanes`, so an entry stays one straight bar however far the range moves.
    public func allDayPlacements(in dayRange: Range<Int>, lanes: [Int]) -> [TimelineAllDayPlacement] {
        let range = dayRange.clamped(to: 0..<days.count)
        return allDayPlacements(overlapping: range).map { placement in
            TimelineAllDayPlacement(
                entry: placement.entry,
                firstDayIndex: max(placement.firstDayIndex, range.lowerBound) - range.lowerBound,
                lastDayIndex: min(placement.lastDayIndex, range.upperBound - 1) - range.lowerBound,
                lane: lanes.firstIndex(of: placement.lane) ?? placement.lane,
                continuesFromBefore: placement.continuesFromBefore || placement.firstDayIndex < range.lowerBound,
                continuesAfter: placement.continuesAfter || placement.lastDayIndex >= range.upperBound
            )
        }
    }

    private func allDayPlacements(overlapping range: Range<Int>) -> [TimelineAllDayPlacement] {
        guard !range.isEmpty else { return [] }
        if range.count == 1 {
            return allDayIndicesByDay[range.lowerBound].map { allDayPlacements[$0] }
        }
        var seen = Set<Int>()
        var result: [TimelineAllDayPlacement] = []
        for dayIndex in range {
            for placementIndex in allDayIndicesByDay[dayIndex] where seen.insert(placementIndex).inserted {
                result.append(allDayPlacements[placementIndex])
            }
        }
        return result
    }
}

extension TimelineTimedPlacement {
    fileprivate func movedToDay(_ newDayIndex: Int) -> TimelineTimedPlacement {
        TimelineTimedPlacement(
            entry: entry,
            interval: interval,
            dayIndex: newDayIndex,
            startHour: startHour,
            endHour: endHour,
            column: column,
            columnSpan: columnSpan,
            columnCount: columnCount,
            continuesFromPreviousDay: continuesFromPreviousDay,
            continuesToNextDay: continuesToNextDay
        )
    }
}
