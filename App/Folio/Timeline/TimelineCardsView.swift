import Planner
import SwiftUI

struct TimelineCardsView: View {
    let layout: TimelineLayout
    let width: CGFloat
    let hourHeight: CGFloat
    let minimumCardHeight: CGFloat
    var draggedEntryIdentifier: String?
    var onSelectEntry: ((TimelineEntry) -> Void)?
    @AppStorage(TimelineSettings.compressesTextKey) private var compressesText = false
    @ScaledMetric(relativeTo: .caption) private var titlePointSize = TimelineMetrics.cardTitlePointSize
    @ScaledMetric(relativeTo: .caption2) private var detailPointSize = TimelineMetrics.cardDetailPointSize
    @ScaledMetric(relativeTo: .caption2) private var joinButtonWidth = TimelineMetrics.joinButtonWidth

    /// The card's own `padding(1)` on each side.
    private let cardInset: CGFloat = 2

    var body: some View {
        let resolver = TimelineCardDetailResolver(
            metrics: TimelineCardTextMetrics(titlePointSize: titlePointSize, detailPointSize: detailPointSize),
            compressesText: compressesText
        )
        let dayWidth = width / CGFloat(max(layout.days.count, 1))
        TimelineSlotLayout(dayCount: layout.days.count, hourHeight: hourHeight, minimumHeight: minimumCardHeight) {
            ForEach(layout.timedPlacements) { placement in
                let slot = TimelineSlot(placement)
                let size = CGSize(
                    width: dayWidth * slot.widthFraction - cardInset,
                    height: slot.height(hourHeight: hourHeight, minimumHeight: minimumCardHeight) - cardInset
                )
                let presentation = resolver.presentation(for: size)
                Group {
                    if placement.entry.kind == .medication {
                        TimelineMedicationCardView(entry: placement.entry)
                    } else if placement.entry.kind == .reminder {
                        TimelineReminderCardView(
                            placement: placement,
                            timeZone: layout.days.calendar.timeZone,
                            presentation: presentation,
                            textMetrics: resolver.metrics,
                            compressesText: compressesText,
                            showsCheckbox: size.width >= resolver.minimumWidth + resolver.metrics.titleLineHeight + 4,
                            onSelect: onSelectEntry
                        )
                    } else {
                        let showsJoinButton = placement.entry.hasMeetingLink && resolver.showsJoinButton(
                            for: presentation, cardSize: size, buttonWidth: joinButtonWidth
                        )
                        TimelineEventCardView(
                            placement: placement,
                            timeZone: layout.days.calendar.timeZone,
                            presentation: presentation,
                            textMetrics: resolver.metrics,
                            compressesText: compressesText,
                            trailingInset: showsJoinButton ? joinButtonWidth : 0,
                            prefersIconRow: size.width < 100
                        )
                        .timelineEntrySelection(placement.entry, onSelect: onSelectEntry)
                        .timelineJoinButton(
                            placement.entry.meetingLink, isShown: showsJoinButton, color: Color(placement.entry.color)
                        )
                    }
                }
                .opacity(placement.entry.id == draggedEntryIdentifier ? 0.35 : 1)
                .timelineSlot(slot)
            }
        }
    }
}
