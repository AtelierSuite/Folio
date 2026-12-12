import Planner
import SwiftUI

/// The shared time grid behind the day, multi-day and week views. `layout` covers every column
/// of every page; `pages` groups them into pages that scroll horizontally under one vertical
/// scroll view, so every page shows the same hours. A `zoom` controller makes it pinch to zoom;
/// without one it stays at `hourHeight`.
struct CalendarTimelineView: View {
    let layout: TimelineLayout
    let pages: TimelinePages
    @Binding var position: ScrollPosition
    var hourHeight: CGFloat = 48
    var zoom: TimelineZoomController?
    var showsDayLabels = true
    var layers: [TimelineLayer] = []
    var initialHour: Double = Self.defaultInitialHour
    var metrics = TimelineMetrics()
    var onSelectEntry: ((TimelineEntry) -> Void)?
    var onScrollPhaseChange: ((ScrollPhase) -> Void)?
    @Environment(TimelineDragController.self) private var drag: TimelineDragController?
    @State private var frames = TimelinePageFrames()
    @State private var scrollPhase = ScrollPhase.idle

    private var gutterLayers: [TimelineLayer] {
        layers.filter { $0.gutterWidth > 0 }
    }

    private var gutterWidth: CGFloat {
        metrics.hourLabelWidth + gutterLayers.reduce(0) { $0 + $1.gutterWidth }
    }

    var body: some View {
        VStack(spacing: 0) {
            TimelineTopChromeView(
                layout: layout,
                pages: pages,
                position: $position,
                frames: frames,
                gutterWidth: gutterWidth,
                gutterLayers: gutterLayers,
                showsDayLabels: showsDayLabels,
                metrics: metrics,
                isScrolling: scrollPhase.isScrolling,
                onSelectEntry: onSelectEntry
            )
            Divider()
            TimelineZoomScrollView(
                zoom: zoom,
                fixedHourHeight: hourHeight,
                initialHour: initialHour,
                verticalInset: metrics.verticalInset
            ) { hourHeight in
                TimelineGridContentView(
                    layout: layout,
                    pages: pages,
                    position: $position,
                    frames: frames,
                    hourHeight: hourHeight,
                    layers: layers,
                    gutterLayers: gutterLayers,
                    metrics: metrics,
                    isPinching: zoom?.isPinching ?? false,
                    onSelectEntry: onSelectEntry,
                    onScrollPhaseChange: { phase in
                        scrollPhase = phase
                        onScrollPhaseChange?(phase)
                    }
                )
            }
        }
        .onGeometryChange(for: CGPoint.self) { $0.frame(in: .global).origin } action: { drag?.globalOrigin = $0 }
        .coordinateSpace(TimelineDragController.coordinateSpace)
    }
}

private struct TimelineTopChromeView: View {
    let layout: TimelineLayout
    let pages: TimelinePages
    @Binding var position: ScrollPosition
    let frames: TimelinePageFrames
    let gutterWidth: CGFloat
    let gutterLayers: [TimelineLayer]
    let showsDayLabels: Bool
    let metrics: TimelineMetrics
    let isScrolling: Bool
    var onSelectEntry: ((TimelineEntry) -> Void)?

    var body: some View {
        let scrolledPage = position.viewID(type: Date.self)
        TimelineDayHeaderView(
            days: layout.days,
            pages: pages,
            frames: frames,
            scrolledPage: scrolledPage,
            gutterWidth: gutterWidth,
            gutterLayers: gutterLayers,
            showsDayLabels: showsDayLabels
        )
        TimelineAllDayStripView(
            layout: layout,
            pages: pages,
            frames: frames,
            scrolledPage: scrolledPage,
            gutterWidth: gutterWidth,
            metrics: metrics,
            isScrolling: isScrolling,
            onSelectEntry: onSelectEntry
        )
    }
}
