import Planner
import SwiftUI

struct TimelineEntryTitleView: View {
    @Environment(\.font) private var titleFont
    let entry: TimelineEntry
    var compressesText = false

    var body: some View {
        if entry.associatedReminderCount > 0 {
            ViewThatFits(in: .horizontal) {
                title(showsCount: true)
                title(showsCount: false)
            }
        } else {
            title(showsCount: false)
                .horizontalTextFit(isEnabled: compressesText)
        }
    }

    private func title(showsCount: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: entry.associatedReminderCount > 0 && !showsCount ? 1 : 3) {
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
                .horizontalTextFit(isEnabled: compressesText && !showsCount && entry.associatedReminderCount > 0)
            if entry.associatedReminderCount > 0 {
                HStack(spacing: 2) {
                    Image(systemName: "checklist")
                        .font(showsCount ? titleFont : titleFont?.scaled(by: 0.8))
                    if showsCount {
                        Text(entry.associatedReminderCount, format: .number)
                    }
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
