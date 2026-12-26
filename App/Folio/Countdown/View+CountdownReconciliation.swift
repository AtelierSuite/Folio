import Planner
import SwiftUI

extension View {
    /// Finished countdowns end on the way to the background, as the finish timer stops once suspended.
    func reconcilesCountdowns(_ countdowns: EventCountdownManager) -> some View {
        modifier(CountdownReconciliationModifier(countdowns: countdowns))
    }
}

private struct CountdownReconciliationModifier: ViewModifier {
    let countdowns: EventCountdownManager
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .onChange(of: scenePhase) { _, phase in
                switch phase {
                case .active: Task { await countdowns.reconcile() }
                case .background: Task { await countdowns.endFinished() }
                default: break
                }
            }
    }
}
