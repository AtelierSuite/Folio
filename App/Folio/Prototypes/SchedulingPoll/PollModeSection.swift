import Planner
import SwiftUI

struct PollModeSection: View {
    @Binding var poll: PollDraft
    @Binding var draft: EventDraft

    private var isPolling: Binding<Bool> {
        Binding(
            get: { poll.isPolling },
            set: { newValue in
                poll.isPolling = newValue
                if newValue && poll.startDates.isEmpty {
                    poll.startDates = [draft.startDate]
                    poll.duration = max(draft.duration, 1800)
                }
            }
        )
    }

    var body: some View {
        Section {
            Picker(selection: isPolling) {
                Text(verbatim: "One Time").tag(false)
                Text(verbatim: "Propose Times").tag(true)
            } label: {
                EmptyView()
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        } footer: {
            if poll.isPolling {
                Text(verbatim: "Each option is held on your calendar until you confirm one.")
            }
        }
    }
}
