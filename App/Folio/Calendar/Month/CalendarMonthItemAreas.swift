import Planner
import SwiftUI

/// Where each day cell leaves room for its items, for the week row to draw its bars over.
nonisolated struct CalendarMonthItemAreasKey: PreferenceKey {
    static var defaultValue: [Date: Anchor<CGRect>] { [:] }

    static func reduce(value: inout [Date: Anchor<CGRect>], nextValue: () -> [Date: Anchor<CGRect>]) {
        value.merge(nextValue()) { _, new in new }
    }
}

struct CalendarMonthItemAreas {
    /// How far a day's item area sits inside its cell, which a bar crosses to reach the next day.
    static let cellInset: CGFloat = 2

    let frames: [CGRect]

    init?(days: [MonthDay], anchors: [Date: Anchor<CGRect>], proxy: GeometryProxy) {
        let frames = days.compactMap { day in anchors[day.date].map { proxy[$0] } }
        guard !frames.isEmpty, frames.count == days.count else { return nil }
        self.frames = frames
    }

    var top: CGFloat {
        frames.map(\.minY).max() ?? 0
    }

    var height: CGFloat {
        max((frames.map(\.maxY).min() ?? 0) - top, 0)
    }

    func frame(of bar: MonthWeekLayout.Bar, rowHeight: CGFloat, spacing: CGFloat) -> CGRect {
        let leading = frames[bar.firstDayIndex].minX - (bar.continuesFromBefore ? Self.cellInset : 0)
        let trailing = frames[bar.lastDayIndex].maxX + (bar.continuesAfter ? Self.cellInset : 0)
        return CGRect(
            x: leading, y: top + CGFloat(bar.row) * (rowHeight + spacing), width: trailing - leading, height: rowHeight
        )
    }
}
