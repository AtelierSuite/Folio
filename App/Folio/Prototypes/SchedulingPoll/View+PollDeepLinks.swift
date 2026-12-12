import Planner
import SwiftUI

extension View {
    func opensPollDeepLinks() -> some View {
        modifier(PollDeepLinkHandler())
    }
}

private struct PollDeepLinkHandler: ViewModifier {
    @State private var openedLink: PollLink?

    func body(content: Content) -> some View {
        content
            .onOpenURL { url in
                if let link = PollDeepLink.parse(url) {
                    openedLink = link
                }
            }
            .sheet(item: $openedLink) { link in
                RemotePollSheet(link: link)
            }
    }
}
