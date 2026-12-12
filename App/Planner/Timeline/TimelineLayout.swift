import Foundation

public struct TimelineLayout: Sendable, Equatable {
    public let days: TimelineDays
    public let timedPlacements: [TimelineTimedPlacement]
    public let allDayPlacements: [TimelineAllDayPlacement]
    let timedByDay: [[TimelineTimedPlacement]]
    let allDayIndicesByDay: [[Int]]

    public init(
        days: TimelineDays,
        timedPlacements: [TimelineTimedPlacement],
        allDayPlacements: [TimelineAllDayPlacement]
    ) {
        self.days = days
        self.timedPlacements = timedPlacements
        self.allDayPlacements = allDayPlacements
        let dayCount = days.count
        var timedBuckets = Array(repeating: [TimelineTimedPlacement](), count: dayCount)
        for placement in timedPlacements where placement.dayIndex >= 0 && placement.dayIndex < dayCount {
            timedBuckets[placement.dayIndex].append(placement)
        }
        timedByDay = timedBuckets

        var allDayBuckets = Array(repeating: [Int](), count: dayCount)
        if dayCount > 0 {
            for (index, placement) in allDayPlacements.enumerated() {
                let lower = max(placement.firstDayIndex, 0)
                let upper = min(placement.lastDayIndex, dayCount - 1)
                if lower <= upper {
                    for dayIndex in lower...upper {
                        allDayBuckets[dayIndex].append(index)
                    }
                }
            }
        }
        allDayIndicesByDay = allDayBuckets
    }

    public static func == (lhs: TimelineLayout, rhs: TimelineLayout) -> Bool {
        lhs.days == rhs.days
            && lhs.timedPlacements == rhs.timedPlacements
            && lhs.allDayPlacements == rhs.allDayPlacements
    }

    public var allDayLaneCount: Int {
        (allDayPlacements.map(\.lane).max() ?? -1) + 1
    }

    public func timedPlacements(onDay dayIndex: Int) -> [TimelineTimedPlacement] {
        guard dayIndex >= 0, dayIndex < timedByDay.count else { return [] }
        return timedByDay[dayIndex]
    }
}
