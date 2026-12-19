import Planner
import SwiftUI

struct TimelineEventCardView: View {
    @Environment(NotesLibrary.self) private var library
    let placement: TimelineTimedPlacement
    let timeZone: TimeZone
    let presentation: TimelineCardPresentation
    let textMetrics: TimelineCardTextMetrics
    let compressesText: Bool
    var trailingInset: CGFloat = 0
    var prefersIconRow = false

    private var entry: TimelineEntry {
        placement.entry
    }

    private let shape = Rectangle()

    var body: some View {
        let color = Color(entry.color)
        let formattedTime = timeDescription
        Group {
            if presentation.detail == .bar {
                shape.fill(color.opacity(0.85))
                    .timelinePriorityTint(entry.reminderPriority, overBar: true)
            } else {
                TimelineEventCardText(
                    entry: entry,
                    timeDescription: formattedTime,
                    presentation: presentation,
                    textMetrics: textMetrics,
                    compressesText: compressesText,
                    prefersIconRow: prefersIconRow
                )
                .timelinePriority(entry.reminderPriority, titleFont: .system(size: textMetrics.titlePointSize))
                .padding(.leading, 6)
                .padding(.trailing, 3 + trailingInset)
                .padding(.vertical, presentation.showsPadding ? textMetrics.verticalPadding / 2 : 0)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .foregroundStyle(color)
                .timelinePriorityTint(entry.reminderPriority)
                .background {
                    if entry.isTentativeHold {
                        DiagonalHatchBackground(color: color)
                    } else {
                        shape.fill(color.opacity(0.22))
                    }
                }
                .overlay(alignment: .leading) {
                    Rectangle()
                        .fill(color)
                        .frame(width: 3)
                }
                .clipShape(shape)
            }
        }
        .padding(1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityTitle)
        .accessibilityValue([formattedTime, entry.location].compactMap { $0 }.joined(separator: ", "))
        .invitationCardStyle(entry.invitationStyle, color: color, in: shape.inset(by: 1))
    }

    private var accessibilityTitle: String {
        guard entry.kind == .reminder else {
            var parts = [entry.title]
            if entry.hasDuplicates {
                parts.append(DuplicateCountBadge.accessibilityDescription(count: entry.duplicateCount))
            }
            if entry.associatedReminderCount > 0 {
                parts.append(String(localized: "Title", table: "AssociatedReminders"))
                parts.append(entry.associatedReminderCount.formatted())
            }
            if let priority = entry.priorityDescription {
                parts.append(priority)
            }
            if let reference = entry.eventReference, library.linkedNotes.hasNote(linkedTo: reference) {
                parts.append(String(localized: "Event.OpenNote", table: "LinkedNotes"))
            }
            return parts.joined(separator: ", ")
        }
        return "\(String(localized: "Accessibility.Reminder", table: "Timeline")), \(entry.title)"
    }

    private var timeDescription: String {
        let style = Date.FormatStyle(date: .omitted, time: .shortened, timeZone: timeZone)
        guard entry.kind == .event else { return placement.interval.start.formatted(style) }
        return "\(placement.interval.start.formatted(style)) – \(placement.interval.end.formatted(style))"
    }
}
