import Planner
import SwiftUI

extension View {
    func opensPollDeepLinks() -> some View {
        modifier(PollDeepLinkHandler())
    }
}

private enum PollDeepLinkDestination: Identifiable {
    case host(SchedulingPoll)
    case guest(PollLink)

    var id: String {
        switch self {
        case let .host(poll): "host-\(poll.id.uuidString)"
        case let .guest(link): "guest-\(link.id)"
        }
    }
}

private struct PollDeepLinkHandler: ViewModifier {
    @Environment(CalendarStore.self) private var store
    @State private var destination: PollDeepLinkDestination?

    func body(content: Content) -> some View {
        content
            .onOpenURL { url in
                openPoll(from: url)
            }
            .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
                if let url = activity.webpageURL {
                    openPoll(from: url)
                }
            }
            .sheet(item: $destination) { activeDestination in
                switch activeDestination {
                case let .host(poll):
                    HostPollSheet(poll: poll)
                case let .guest(link):
                    RemotePollSheet(link: link)
                }
            }
    }

    private func openPoll(from url: URL) {
        guard let link = PollDeepLink.parse(url) else { return }
        if let localPoll = SchedulingPollStore.shared.poll(forLinkID: link.id),
           SchedulingPollStore.shared.hostToken(for: localPoll) != nil {
            destination = .host(localPoll)
            return
        }
        if let hostToken = PollHostTokenStore.token(forPollID: link.id) {
            Task {
                if let remote = try? await PollWebClient.fetchPoll(link: link) {
                    let reconstructed = await SchedulingPollStore.shared.reconstructPoll(
                        from: remote,
                        hostToken: hostToken,
                        store: store
                    )
                    destination = .host(reconstructed)
                } else {
                    destination = .guest(link)
                }
            }
            return
        }
        destination = .guest(link)
    }
}

private struct HostPollSheet: View {
    @Environment(\.dismiss) private var dismiss
    let poll: SchedulingPoll

    var body: some View {
        NavigationStack {
            PollSummaryView(poll: poll)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(role: .confirm) { dismiss() }
                    }
                }
        }
    }
}
