import Planner
import SwiftUI

struct TimelineEntryTitleView: View {
    @Environment(\.font) private var titleFont
    @Environment(NotesLibrary.self) private var library
    let entry: TimelineEntry
    var compressesText = false

    var body: some View {
        let linked = entry.eventReference.map { library.linkedNotes.hasNote(linkedTo: $0) } ?? false
        if entry.associatedReminderCount > 0 || linked {
            ViewThatFits(in: .horizontal) {
                title(linked: linked, compact: false)
                title(linked: linked, compact: true)
            }
        } else {
            title(linked: false, compact: false)
                .horizontalTextFit(isEnabled: compressesText)
        }
    }

    private func title(linked: Bool, compact: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: compact ? 1 : 3) {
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
                .horizontalTextFit(isEnabled: compressesText && compact)
            if entry.associatedReminderCount > 0 {
                icon(Image(systemName: "checklist"), compact: compact)
                    .accessibilityLabel(String(localized: "Title", table: "AssociatedReminders"))
                    .accessibilityValue(entry.associatedReminderCount.formatted())
            }
            if linked {
                icon(Image("steno"), compact: compact)
                    .scaleEffect(1.12)
                    .accessibilityLabel(String(localized: "Event.OpenNote", table: "LinkedNotes"))
            }
            DuplicateCountBadge(count: entry.duplicateCount)
        }
    }

    private func icon(_ image: Image, compact: Bool) -> some View {
        image
            .font(compact ? titleFont?.scaled(by: 0.8) : titleFont)
            .imageScale(.small)
            .fixedSize()
    }
}
