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
    @State private var settledLaneCount: Int?

    var body: some View {
        let laneCount = isScrolling ? (settledLaneCount ?? laneCountOnScreen) : laneCountOnScreen
        let visibleLaneCount = settledLaneCount ?? laneCount
        let isHidden = visibleLaneCount == 0
        HStack(alignment: .top, spacing: 0) {
            if !isHidden {
                Text(String(localized: "AllDay", table: "Timeline"))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .frame(width: gutterWidth - 6, height: metrics.allDayLaneHeight, alignment: .trailing)
                    .padding(.trailing, 6)
                ScrollView(.vertical) {
                    TimelinePagedRow(frames: frames, pages: pages, scrolledPage: scrolledPage) { page in
                        TimelineAllDayPageView(
                            layout: pages.dayRange(of: page).map(layout.page) ?? layout.page(0..<0),
                            laneCount: max(laneCount, 1),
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
        .onChange(of: laneCount, initial: true) { settleLaneCount(laneCount) }
        .onChange(of: isScrolling) { settleLaneCount(laneCount) }
    }

    /// The strip only resizes once a scroll comes to rest, so it doesn't jump as pages pass by.
    private func settleLaneCount(_ laneCount: Int) {
        guard !isScrolling, settledLaneCount != laneCount else { return }
        if settledLaneCount == nil {
            settledLaneCount = laneCount
        } else {
            withAnimation(.snappy) { settledLaneCount = laneCount }
        }
    }

    /// Lanes are counted over the days on screen, so the strip only grows for what can be seen.
    private var laneCountOnScreen: Int {
        guard let scrolledPage, let range = pages.dayRange(of: scrolledPage) else { return layout.allDayLaneCount }
        return layout.allDayLaneCount(in: range.lowerBound..<(range.lowerBound + pages.columnsOnScreen))
    }
}

struct TimelineAllDayPageView: View {
    @Environment(TimelineDragController.self) private var drag: TimelineDragController?
    let layout: TimelineLayout
    let laneCount: Int
    let laneHeight: CGFloat
    var onSelectEntry: ((TimelineEntry) -> Void)?

    var body: some View {
        TimelineAllDayLayout(dayCount: layout.days.count, laneCount: laneCount, laneHeight: laneHeight) {
            ForEach(layout.allDayPlacements) { placement in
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
