import Planner
import SwiftUI

struct TimelineEntryTitleView: View {
    let entry: TimelineEntry

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            if entry.kind == .reminder {
                Image(systemName: "circle")
                    .imageScale(.small)
                    .accessibilityLabel(String(localized: "Accessibility.Reminder", table: "Timeline"))
            }
            if entry.isBirthday {
                BirthdayGlyph()
                    .imageScale(.small)
            }
            Text(entry.title)
            if entry.associatedReminderCount > 0 {
                HStack(spacing: 2) {
                    Image(systemName: "checklist")
                    Text(entry.associatedReminderCount, format: .number)
                }
                .imageScale(.small)
                .fixedSize()
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(String(localized: "Title", table: "AssociatedReminders"))
                .accessibilityValue(entry.associatedReminderCount.formatted())
            }
            DuplicateCountBadge(count: entry.duplicateCount)
        }
    }
}
