import Planner
import SwiftUI

struct CalendarMultiDayView: View {
    @Environment(CalendarNavigation.self) private var navigation
    @AppStorage("Calendar.MultiDayCount") private var dayCount: MultiDayCount = .three
    @Environment(\.platformCapabilities) private var capabilities
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif

    var body: some View {
        CalendarTimelineContainer(
            unit: .day,
            columnsOnScreen: dayCount.rawValue,
            initialDate: navigation.initialSelectedDate,
            calendar: navigation.calendar,
            pageStep: .day,
            zoomScope: .multiDay
        )
        .environment(\.timelineDayHeaderStyle, .inline)
        .toolbar {
            if !isCompact && !capabilities.supports(.calendarViewMenuCommands) {
                ToolbarItem(placement: .primaryAction) {
                    MultiDayCountPicker(dayCount: $dayCount)
                        .pickerStyle(.menu)
                }
            }
        }
    }

    private var isCompact: Bool {
        #if os(iOS)
        horizontalSizeClass == .compact
        #else
        false
        #endif
    }
}
