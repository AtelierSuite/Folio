import Planner
import SwiftUI

struct CalendarDayView: View {
    @Environment(CalendarNavigation.self) private var navigation

    var body: some View {
        CalendarTimelineContainer(
            unit: .day,
            columnsOnScreen: 1,
            initialDate: navigation.initialSelectedDate,
            calendar: navigation.calendar,
            pageStep: .day,
            zoomScope: .day
        ) {
            CalendarDayLinkedNoteSlot()
        }
        .environment(\.timelineDayHeaderStyle, .inline)
    }
}
