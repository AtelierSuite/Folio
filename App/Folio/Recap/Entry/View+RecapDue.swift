import Planner
import SwiftUI

private struct RecapDueTracking: ViewModifier {
    @Environment(RecapCenter.self) private var recap
    @Binding var isDue: Bool

    func body(content: Content) -> some View {
        content
            .task(id: Key(recap: recap)) {
                while !Task.isCancelled {
                    isDue = recap.isDueToday()
                    try? await Task.sleep(for: .seconds(60))
                }
            }
    }

    private struct Key: Equatable {
        let isEnabled: Bool
        let trigger: RecapTrigger
        let minutes: Int
        let earliestMinutes: Int
        let days: RecapDays
        let reviewedDayKey: String?

        @MainActor
        init(recap: RecapCenter) {
            isEnabled = recap.isEnabled
            trigger = recap.trigger
            minutes = recap.minutes
            earliestMinutes = recap.earliestMinutes
            days = recap.days
            reviewedDayKey = recap.reviewedDayKey
        }
    }
}

extension View {
    /// Sets `isDue` while today's recap is due and not yet reviewed.
    func tracksRecapDue(into isDue: Binding<Bool>) -> some View {
        modifier(RecapDueTracking(isDue: isDue))
    }
}
