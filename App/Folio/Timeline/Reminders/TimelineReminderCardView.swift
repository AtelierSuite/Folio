import Planner
import SwiftUI

/// A timed reminder: the checkbox toggles it, the rest of the card opens it.
struct TimelineReminderCardView: View {
    let placement: TimelineTimedPlacement
    let timeZone: TimeZone
    let presentation: TimelineCardPresentation
    let textMetrics: TimelineCardTextMetrics
    let compressesText: Bool
    var onSelect: ((TimelineEntry) -> Void)?

    private var entry: TimelineEntry {
        placement.entry
    }

    private let shape = Rectangle()

    var body: some View {
        let color = Color(entry.color)
        Group {
            if presentation.detail == .bar {
                shape.fill(color.opacity(entry.isCompleted ? 0.4 : 0.85))
                    .timelinePriorityTint(entry.reminderPriority, overBar: true)
                    .timelineEntrySelection(entry, onSelect: onSelect)
                    .accessibilityLabel(entry.reminderAccessibilityTitle)
            } else {
                let formattedTime = timeDescription
                let titleOnly = presentation.detail == .title
                HStack(alignment: titleOnly ? .center : .top, spacing: 2) {
                    TimelineReminderCheckbox(entry: entry)
                        .font(.system(size: textMetrics.titlePointSize))
                    TimelineReminderCardText(
                        entry: entry,
                        timeDescription: formattedTime,
                        presentation: presentation,
                        textMetrics: textMetrics,
                        compressesText: compressesText
                    )
                    .frame(
                        maxWidth: .infinity, maxHeight: .infinity,
                        alignment: titleOnly ? .leading : .topLeading
                    )
                    .timelinePriority(entry.reminderPriority, titleFont: .system(size: textMetrics.titlePointSize))
                    .contentShape(.rect)
                    .timelineEntrySelection(entry, onSelect: onSelect)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(entry.reminderAccessibilityTitle)
                    .accessibilityValue(formattedTime)
                    .accessibilityHint(String(localized: "Card.OpenHint", table: "Reminders"))
                }
                .padding(.leading, 5)
                .padding(.trailing, 3)
                .padding(.vertical, presentation.showsPadding ? textMetrics.verticalPadding / 2 : 0)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .timelinePriorityTint(entry.reminderPriority)
                .background(color.opacity(entry.isCompleted ? 0.1 : 0.22), in: shape)
                .overlay(alignment: .leading) {
                    Rectangle()
                        .fill(color)
                        .frame(width: 3)
                }
                .clipShape(shape)
            }
        }
        .padding(1)
    }

    private var timeDescription: String {
        placement.interval.start.formatted(Date.FormatStyle(date: .omitted, time: .shortened, timeZone: timeZone))
    }
}
