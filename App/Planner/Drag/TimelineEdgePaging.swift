import CoreGraphics
import Foundation

/// A drag held against the leading or trailing edge of the timeline turns the page,
/// so an item can be moved to days that aren't shown.
public struct TimelineEdgePaging: Sendable, Equatable {
    public let edgeWidth: CGFloat = 24
    public let holdDuration = Duration.milliseconds(600)
    public let repeatInterval = Duration.milliseconds(1200)

    public init() {}

    public func direction(pointerX: CGFloat, width: CGFloat) -> CalendarPageDirection? {
        guard width > edgeWidth * 4 else { return nil }
        if pointerX < edgeWidth { return .backward }
        if pointerX > width - edgeWidth { return .forward }
        return nil
    }
}
