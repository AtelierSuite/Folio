import Planner
import SwiftUI

struct CalendarMonthEventChip: View {
    let entry: TimelineEntry
    @AppStorage(TimelineSettings.compressesTextKey) private var compressesText = false

    private let shape = Rectangle()

    var body: some View {
        TimelineEntryTitleView(entry: entry)
            .horizontalTextFit(isEnabled: compressesText)
            .font(.caption2.weight(.semibold))
            .lineLimit(1)
            .padding(.horizontal, 3)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .timelineCardFill(for: entry, in: shape)
    }
}
