import SwiftUI

extension Color {
    public init(_ timelineColor: TimelineColor) {
        self.init(red: timelineColor.red, green: timelineColor.green, blue: timelineColor.blue)
    }
}
