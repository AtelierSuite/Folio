import Planner
import SwiftUI

struct TimelineAllDayStripView: View {
    let layout: TimelineLayout
    let pages: TimelinePages
    let frames: TimelinePageFrames
    let scrolledPage: Date?
    let gutterWidth: CGFloat
    let metrics: TimelineMetrics
    let isScrolling: Bool
    var onSelectEntry: ((TimelineEntry) -> Void)?
    @State private var settledLanes: [Int]?

    var body: some View {
        let lanesOnScreen = lanesOnScreen
        let visibleLaneCount = (settledLanes ?? lanesOnScreen).count
        let isHidden = visibleLaneCount == 0
        HStack(alignment: .top, spacing: 0) {
            if !isHidden {
                Text(String(localized: "AllDay", table: "Timeline"))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .frame(width: gutterWidth - 6, height: metrics.allDayLaneHeight, alignment: .trailing)
                    .padding(.trailing, 6)
                ScrollView(.vertical) {
                    TimelinePagedSpan(frames: frames, pages: pages, scrolledPage: scrolledPage) { dayRange in
                        let lanes = shownLanes(in: dayRange, lanesOnScreen: lanesOnScreen)
                        TimelineAllDayPageView(
                            placements: layout.allDayPlacements(in: dayRange, lanes: lanes),
                            dayCount: dayRange.count,
                            laneCount: max(lanes.count, 1),
                            laneHeight: metrics.allDayLaneHeight,
                            onSelectEntry: onSelectEntry
                        )
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .frame(height: min(CGFloat(visibleLaneCount), metrics.maximumVisibleAllDayLanes) * metrics.allDayLaneHeight)
        .clipped()
        .padding(.vertical, isHidden ? 0 : 2)
        .onChange(of: lanesOnScreen, initial: true) { settleLanes(lanesOnScreen) }
        .onChange(of: isScrolling) { settleLanes(lanesOnScreen) }
    }

    /// The strip only resizes and closes up empty lanes once a scroll comes to rest, so it doesn't
    /// jump as pages pass by.
    private func settleLanes(_ lanes: [Int]) {
        guard !isScrolling, settledLanes != lanes else { return }
        if settledLanes == nil {
            settledLanes = lanes
        } else {
            withAnimation(.snappy) { settledLanes = lanes }
        }
    }

    /// Only the lanes used on the days on screen are kept, so the strip only grows for what can be seen.
    private var lanesOnScreen: [Int] {
        guard let scrolledPage, let range = pages.dayRange(of: scrolledPage) else {
            return Array(0..<layout.allDayLaneCount)
        }
        return layout.allDayLanes(in: range.lowerBound..<(range.lowerBound + pages.columnsOnScreen))
    }

    private func shownLanes(in dayRange: Range<Int>, lanesOnScreen: [Int]) -> [Int] {
        Set(settledLanes ?? lanesOnScreen).union(layout.allDayLanes(in: dayRange)).sorted()
    }
}

struct TimelineAllDayPageView: View {
    @Environment(TimelineDragController.self) private var drag: TimelineDragController?
    let placements: [TimelineAllDayPlacement]
    let dayCount: Int
    let laneCount: Int
    let laneHeight: CGFloat
    var onSelectEntry: ((TimelineEntry) -> Void)?

    var body: some View {
        TimelineAllDayLayout(dayCount: dayCount, laneCount: laneCount, laneHeight: laneHeight) {
            ForEach(placements) { placement in
                Group {
                    if placement.entry.kind == .reminder {
                        TimelineAllDayReminderCardView(placement: placement, onSelect: onSelectEntry)
                    } else {
                        TimelineAllDayCardView(placement: placement)
                            .timelineEntrySelection(placement.entry, onSelect: onSelectEntry)
                    }
                }
                .opacity(placement.entry.id == drag?.draggedEntryID ? 0.35 : 1)
                .timelineReminderPlacing(placement.entry, drag: drag)
                .timelineAllDayPlacement(placement)
            }
        }
    }
}
