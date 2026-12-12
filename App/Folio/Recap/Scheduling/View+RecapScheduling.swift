import Planner
import SwiftUI

private struct RecapScheduling: ViewModifier {
    let center: RecapCenter
    let calendarStore: CalendarStore
    let workWeek: WorkWeekPreferences
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .task(id: Key(revision: calendarStore.contentRevision, workdays: workWeek.workdays)) {
                await center.reschedule()
            }
            .onChange(of: scenePhase) { _, phase in
                guard phase == .background, center.isEnabled else { return }
                Task { await center.reschedule() }
            }
    }

    private struct Key: Equatable {
        let revision: Int
        let workdays: Set<Int>
    }
}

extension View {
    /// Keeps the pending recap prompts in step with the calendar, since their text counts the day's items.
    func schedulesRecap(
        _ center: RecapCenter, calendarStore: CalendarStore, workWeek: WorkWeekPreferences
    ) -> some View {
        modifier(RecapScheduling(center: center, calendarStore: calendarStore, workWeek: workWeek))
    }
}
