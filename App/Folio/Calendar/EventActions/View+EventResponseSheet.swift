#if os(iOS)
import EventKit
#endif
import Planner
import SwiftUI

extension View {
    /// Apple's event view, for answering an invitation from the quick actions.
    @ViewBuilder
    func eventResponseSheet(event: Binding<CalendarEvent?>) -> some View {
        #if os(iOS)
        sheet(item: event) { invitation in
            EventResponseSheetLoader(reference: invitation.reference) {
                event.wrappedValue = nil
            }
        }
        #else
        self
        #endif
    }
}

#if os(iOS)
private struct EventResponseSheetLoader: View {
    let reference: CalendarItemReference
    let onDismiss: () -> Void
    @State private var eventKitEvent: EKEvent?

    var body: some View {
        Group {
            if let eventKitEvent {
                EventResponseSheet(event: eventKitEvent, onFinish: onDismiss)
                    .ignoresSafeArea()
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task(id: reference) {
            let loaded = await Self.loadEvent(for: reference).event
            guard !Task.isCancelled else { return }
            if let loaded {
                eventKitEvent = loaded
            } else {
                onDismiss()
            }
        }
    }

    private nonisolated struct EventTransferBox: @unchecked Sendable {
        let event: EKEvent?
    }

    @concurrent
    private nonisolated static func loadEvent(for reference: CalendarItemReference) async -> EventTransferBox {
        EventTransferBox(event: EventKitDataSource.shared.eventKitEvent(for: reference))
    }
}
#endif
