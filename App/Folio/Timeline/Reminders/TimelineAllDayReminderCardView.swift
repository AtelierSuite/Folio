import Planner
import SwiftUI

struct TimelineAllDayReminderCardView: View {
    let placement: TimelineAllDayPlacement
    var onSelect: ((TimelineEntry) -> Void)?

    private var entry: TimelineEntry {
        placement.entry
    }

    var body: some View {
        HStack(spacing: 3) {
            TimelineReminderCheckbox(entry: entry)
            TimelineReminderTitleView(entry: entry)
                .lineLimit(1)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .timelinePriority(entry.reminderPriority)
                .contentShape(.rect)
                .timelineEntrySelection(entry, onSelect: onSelect)
                .accessibilityLabel(entry.reminderAccessibilityTitle)
                .accessibilityValue(entry.isOverdue ? String(localized: "Card.Overdue", table: "Reminders") : "")
                .accessibilityHint(String(localized: "Card.OpenHint", table: "Reminders"))
        }
        .font(.caption.weight(.semibold))
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .timelinePriorityTint(entry.reminderPriority)
        .background(Color(entry.color).opacity(entry.isCompleted ? 0.12 : 0.3), in: .rect)
        .padding(1)
    }
}
