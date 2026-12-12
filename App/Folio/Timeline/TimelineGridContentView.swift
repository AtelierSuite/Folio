import Planner
import SwiftUI

/// The hour labels and gutter layers, which stay put, next to the horizontally scrolling pages.
struct TimelineGridContentView: View {
    @Environment(TimelineDragController.self) private var drag: TimelineDragController?
    let layout: TimelineLayout
    let pages: TimelinePages
    @Binding var position: ScrollPosition
    let frames: TimelinePageFrames
    let hourHeight: CGFloat
    let layers: [TimelineLayer]
    let gutterLayers: [TimelineLayer]
    let metrics: TimelineMetrics
    let isPinching: Bool
    var onSelectEntry: ((TimelineEntry) -> Void)?
    var onScrollPhaseChange: ((ScrollPhase) -> Void)?

    var body: some View {
        let cardsLayout = hourHeight > 0
            ? layout.fittingCards(minimumHours: Double(minimumCardHeight / hourHeight)) : layout
        HStack(alignment: .top, spacing: 0) {
            TimelineGutterColumnView(
                days: layout.days,
                pages: pages,
                position: $position,
                frames: frames,
                hourHeight: hourHeight,
                layers: layers,
                gutterLayers: gutterLayers,
                hourLabelWidth: metrics.hourLabelWidth
            )
            TimelinePageScrollView(
                pages: pages,
                position: $position,
                frames: frames,
                isScrollDisabled: isPinching,
                onScrollPhaseChange: onScrollPhaseChange
            ) { page, pageWidth in
                TimelinePageGridView(
                    layout: pages.dayRange(of: page).map(cardsLayout.page) ?? cardsLayout.page(0..<0),
                    pageWidth: pageWidth,
                    hourHeight: hourHeight,
                    layers: layers,
                    metrics: metrics,
                    onSelectEntry: onSelectEntry
                )
            }
        }
        .frame(height: hourHeight * 24)
        .padding(.vertical, metrics.verticalInset)
        .onChange(of: DragLayoutKey(layout: cardsLayout, hourHeight: hourHeight), initial: true) { _, key in
            drag?.update(
                layout: key.layout,
                hourHeight: key.hourHeight,
                minimumCardHeight: metrics.minimumCardHeight(hourHeight: key.hourHeight)
            )
        }
    }

    private var minimumCardHeight: CGFloat {
        metrics.minimumCardHeight(hourHeight: hourHeight)
    }
}

private struct TimelineGutterColumnView: View {
    let days: TimelineDays
    let pages: TimelinePages
    @Binding var position: ScrollPosition
    let frames: TimelinePageFrames
    let hourHeight: CGFloat
    let layers: [TimelineLayer]
    let gutterLayers: [TimelineLayer]
    let hourLabelWidth: CGFloat

    var body: some View {
        TimelineLayersView(
            layers: gutterLayers,
            context: TimelineLayerContext(days: gutterDays, hourHeight: hourHeight)
        )
        ZStack(alignment: .topLeading) {
            TimelineBehindHourLabelsView(
                layers: layers.filter { $0.placement == .behindHourLabels },
                days: days,
                gutterDays: gutterDays,
                pages: pages,
                frames: frames,
                hourHeight: hourHeight,
                width: hourLabelWidth
            )
            TimelineHourLabelsView(
                allDays: days,
                fallbackDays: gutterDays,
                pages: pages,
                frames: frames,
                hourHeight: hourHeight,
                width: hourLabelWidth
            )
        }
    }

    /// Gutter layers, such as a second time zone, label the hours of the page in view.
    private var gutterDays: TimelineDays {
        let page = position.viewID(type: Date.self) ?? pages.starts.first
        let range = page.flatMap(pages.dayRange(of:)) ?? 0..<min(pages.daysPerPage, days.count)
        return days.slice(range)
    }
}

private struct TimelineBehindHourLabelsView: View {
    let layers: [TimelineLayer]
    let days: TimelineDays
    let gutterDays: TimelineDays
    let pages: TimelinePages
    let frames: TimelinePageFrames
    let hourHeight: CGFloat
    let width: CGFloat

    var body: some View {
        if !layers.isEmpty {
            TimelineLayersView(
                layers: layers,
                context: TimelineLayerContext(
                    days: gutterDays, hourHeight: hourHeight, todayOnScreen: todayOnScreen
                )
            )
            .frame(width: width, height: hourHeight * 24, alignment: .topLeading)
        }
    }

    private var todayOnScreen: Double {
        let now = Date.now
        guard frames.viewportWidth > 0,
              let shown = frames.shownPages,
              let firstIndex = pages.index(of: shown.firstPage),
              let today = days.intervals.firstIndex(where: { $0.contains(now) })
        else { return 0 }
        let columnWidth = frames.viewportWidth / CGFloat(max(pages.columnsOnScreen, 1))
        let firstDay = pages.dayRange(ofPageAt: firstIndex).lowerBound
        let leading = frames.leadingOffset + CGFloat(today - firstDay) * columnWidth
        let visible = min(leading + columnWidth, frames.viewportWidth) - max(leading, 0)
        return Double(min(max(visible / columnWidth, 0), 1))
    }
}

private struct DragLayoutKey: Equatable {
    let layout: TimelineLayout
    let hourHeight: CGFloat
}

extension TimelineSlot {
    init(_ segment: TimelineDaySegment) {
        self.init(dayIndex: segment.dayIndex, startHour: segment.startHour, endHour: segment.endHour)
    }

    init(_ position: TimelineTimePosition) {
        self.init(dayIndex: position.dayIndex, startHour: position.hour, endHour: position.hour)
    }

    init(_ placement: TimelineTimedPlacement) {
        self.init(
            dayIndex: placement.dayIndex,
            startHour: placement.startHour,
            endHour: placement.endHour,
            leadingFraction: placement.leadingFraction,
            widthFraction: placement.widthFraction
        )
    }
}
