import Planner
import SwiftUI

private struct RecapScheduling: ViewModifier {
    let center: RecapCenter
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .onChange(of: scenePhase) { _, phase in
                guard phase == .background, center.isEnabled else { return }
                Task { await center.reschedule() }
            }
    }
}

extension View {
    /// Keeps the pending recap prompts in step with the calendar, since their text counts the day's items.
    func schedulesRecap(_ center: RecapCenter) -> some View {
        modifier(RecapScheduling(center: center))
    }
}
