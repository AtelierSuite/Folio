import Planner
import SwiftUI

struct TimelineHourLabelsView: View {
    @Environment(SystemTimeObserver.self) private var systemTime: SystemTimeObserver?
    let allDays: TimelineDays
    let fallbackDays: TimelineDays
    let pages: TimelinePages
    let frames: TimelinePageFrames
    let hourHeight: CGFloat
    let width: CGFloat
    @ScaledMetric(relativeTo: .caption2) private var labelHeight = TimelineMetrics.cardDetailPointSize * 1.2

    var body: some View {
        let days = shownDays
        let hourStyle = Date.FormatStyle(timeZone: .gmt).hour().minute()
        TimelineView(.everyMinute) { context in
            let currentTime = days.position(of: context.date)
            ZStack(alignment: .topTrailing) {
                ForEach(visibleHours(around: currentTime), id: \.self) { hour in
                    label(Self.label(forHour: hour, style: hourStyle), atHour: Double(hour))
                        .foregroundStyle(.secondary)
                }
                if let currentTime {
                    TimelineCurrentTimeLabelView(
                        text: context.date.formatted(.dateTime.hour().minute()),
                        dayIndex: currentTime.dayIndex,
                        frames: frames,
                        columnsOnScreen: pages.columnsOnScreen,
                        width: width
                    )
                    .position(x: width / 2, y: CGFloat(currentTime.hour) * hourHeight)
                }
            }
        }
        .id(systemTime?.changeCount)
        .frame(width: width, height: hourHeight * 24, alignment: .topLeading)
        .accessibilityHidden(true)
    }

    private var shownDays: TimelineDays {
        guard let shown = frames.shownPages, let firstIndex = pages.index(of: shown.firstPage) else {
            return fallbackDays
        }
        let lowerBound = pages.dayRange(ofPageAt: firstIndex).lowerBound
        let upperBound = min(pages.dayRange(ofPageAt: firstIndex + shown.count - 1).upperBound, allDays.count)
        return allDays.slice(lowerBound..<max(upperBound, lowerBound))
    }

    private func label(_ text: String, atHour hour: Double) -> some View {
        Text(text)
            .font(.caption2)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(width: width - 6, alignment: .trailing)
            .position(x: (width - 6) / 2, y: CGFloat(hour) * hourHeight)
    }

    /// Hour labels that would overlap the current time label are hidden, like Calendar does.
    private func visibleHours(around currentTime: TimelineTimePosition?) -> [Int] {
        let labelStride = TimelineHourLabelStride.stride(hourHeight: hourHeight, labelHeight: labelHeight)
        let hours = Array(stride(from: 0, to: 24, by: labelStride))
        guard let currentTime else { return hours }
        return hours.filter { hour in
            abs(Double(hour) - currentTime.hour) * hourHeight >= labelHeight
        }
    }

    /// Formatted in GMT so the labels show wall clock hours, even on DST days.
    private static func label(forHour hour: Int, style: Date.FormatStyle) -> String {
        Date(timeIntervalSinceReferenceDate: Double(hour) * 3600).formatted(style)
    }
}

private struct TimelineCurrentTimeLabelView: View {
    let text: String
    let dayIndex: Int
    let frames: TimelinePageFrames
    let columnsOnScreen: Int
    let width: CGFloat

    var body: some View {
        let isJoinedToLine = dayIndex == leadingColumnIndex
        HStack(spacing: 0) {
            Text(text)
                .font(.caption2)
                .fontWeight(.semibold)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(.white)
                .padding(.horizontal, 4)
                .padding(.vertical, 1)
                .background(.red, in: .capsule)
            Rectangle()
                .fill(.red)
                .frame(width: 4, height: 2)
                .scaleEffect(x: isJoinedToLine ? 1 : 0, anchor: .leading)
                .animation(.easeOut(duration: 0.15), value: isJoinedToLine)
        }
        .frame(width: width, alignment: .trailing)
    }

    private var leadingColumnIndex: Int {
        let columnWidth = frames.viewportWidth / CGFloat(max(columnsOnScreen, 1))
        guard columnWidth > 0 else { return 0 }
        return Int(((-frames.leadingOffset + 0.5) / columnWidth).rounded(.down))
    }
}
