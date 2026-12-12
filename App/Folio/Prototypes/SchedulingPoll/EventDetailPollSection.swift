import Planner
import SwiftUI

struct EventDetailPollSection: View {
    let event: CalendarEvent
    @State private var presentedRemoteLink: PollLink?

    var body: some View {
        if let poll = SchedulingPollStore.shared.poll(containing: event.reference) {
            Section {
                NavigationLink {
                    PollSummaryView(poll: poll)
                } label: {
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: poll.confirmedHoldID == nil ? "Proposed Times" : "Scheduling Poll")
                            Text(verbatim: "\(poll.holds.count) options · \(poll.respondents.count) responses")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: "calendar.badge.checkmark")
                    }
                }
            }
        } else if let url = event.url, let link = PollDeepLink.parse(url) {
            Section {
                Button {
                    presentedRemoteLink = link
                } label: {
                    Label {
                        Text(verbatim: "Open Scheduling Poll")
                    } icon: {
                        Image(systemName: "calendar.badge.checkmark")
                    }
                }
            }
            .sheet(item: $presentedRemoteLink) { remoteLink in
                RemotePollSheet(link: remoteLink)
            }
        }
    }
}
