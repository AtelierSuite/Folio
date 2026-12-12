import Planner
import SwiftUI

/// Scrolls the timeline while a drag is held near its top or bottom edge.
struct TimelineDragAutoScrollModifier: ViewModifier {
    @Environment(TimelineDragController.self) private var drag: TimelineDragController?
    @Binding var position: ScrollPosition
    let pinch: TimelinePinchState
    let contentHeight: CGFloat

    private let autoScroll = TimelineAutoScroll()
    private let maximumFrameDuration = 1.0 / 30

    private var isAutoScrolling: Bool {
        (drag?.autoScrollSpeed ?? 0) != 0
    }

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGRect.self) { $0.frame(in: TimelineDragController.coordinateSpace) } action: {
                drag?.viewportFrame = $0
            }
            .background {
                TimelineView(.animation(paused: !isAutoScrolling)) { context in
                    Color.clear
                        .onChange(of: context.date) { previousDate, currentDate in
                            step(elapsed: min(currentDate.timeIntervalSince(previousDate), maximumFrameDuration))
                        }
                }
            }
    }

    private func step(elapsed: TimeInterval) {
        guard elapsed > 0, let speed = drag?.autoScrollSpeed, speed != 0 else { return }
        let offset = autoScroll.offset(
            afterScrolling: pinch.scrollOffset, speed: speed, for: elapsed,
            contentHeight: contentHeight, viewportHeight: pinch.viewportHeight
        )
        if offset != pinch.scrollOffset {
            position.scrollTo(y: offset)
            pinch.scrollOffset = offset
        }
    }
}
