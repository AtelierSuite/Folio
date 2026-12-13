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
                Text(String(localized: "Mode.OneTime", table: "SchedulingPoll")).tag(false)
                Text(String(localized: "Mode.ProposeTimes", table: "SchedulingPoll")).tag(true)
            } label: {
                EmptyView()
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        } footer: {
            if poll.isPolling {
                Text(String(localized: "Mode.Footer", table: "SchedulingPoll"))
            }
        }
        #if os(iOS)
        .listSectionMargins(.top, 0)
        #endif
    }
}
