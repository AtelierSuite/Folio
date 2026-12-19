import Planner
import SwiftUI

struct EventDetailInfoSection: View {
    let event: CalendarEvent
    let draft: EventDraft?

    var body: some View {
        Section {
            if event.isDelayedByFlexTime {
                EventDetailFlexTimeRow(event: event)
            }
            ForEach(draft?.alerts ?? []) { alert in
                LabeledContent(
                    String(localized: "Field.Alert", table: "EventEditor"),
                    value: alert.title(isAllDay: event.isAllDay)
                )
            }
            if let url = event.url {
                Link(destination: url) {
                    Label(url.absoluteString, systemImage: "link")
                        .lineLimit(1)
                }
            }
            if let notes = event.notes, !notes.isEmpty {
                Text(notes)
                    .textSelection(.enabled)
            }
        }
    }
}
