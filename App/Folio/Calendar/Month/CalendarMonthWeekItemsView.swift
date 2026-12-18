import Planner
import SwiftUI

/// A week's chips and "+N more" labels, drawn over its day cells so a chip can run across days.
struct CalendarMonthWeekItemsView: View {
    @ScaledMetric(relativeTo: .caption2) private var rowHeight: CGFloat = 15
    let layout: MonthWeekLayout
    let days: [MonthDay]
    let areas: CalendarMonthItemAreas
    let dropTarget: (MonthDay) -> Binding<Bool>
    let onDrop: (CalendarItemDragPayload, MonthDay, CGRect) -> Bool

    private static let spacing: CGFloat = 2

    var body: some View {
        let capacity = MonthCellOverflow.capacity(height: areas.height, rowHeight: rowHeight, spacing: Self.spacing)
        let visible = layout.visibleItems(capacity: capacity)
        ZStack(alignment: .topLeading) {
            ForEach(visible.bars) { bar in
                let frame = areas.frame(of: bar, rowHeight: rowHeight, spacing: Self.spacing)
                CalendarMonthBarView(
                    bar: bar, days: Array(days[bar.dayIndices]), dropTarget: dropTarget, onDrop: onDrop
                )
                .frame(width: frame.width, height: frame.height)
                .offset(x: frame.minX, y: frame.minY)
            }
            ForEach(Array(visible.hiddenCountByDay.enumerated()), id: \.offset) { dayIndex, hiddenCount in
                if hiddenCount > 0 {
                    let frame = areas.frames[dayIndex]
                    CalendarMonthMoreLabel(count: hiddenCount)
                        .frame(width: frame.width, height: rowHeight, alignment: .leading)
                        .offset(
                            x: frame.minX, y: areas.top + CGFloat(visible.moreRow) * (rowHeight + Self.spacing)
                        )
                        .allowsHitTesting(false)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
