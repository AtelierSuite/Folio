import Planner
import SwiftUI

struct CalendarMonthEntryChip: View {
    let entry: TimelineEntry

    var body: some View {
        Group {
            if entry.kind == .reminder {
                CalendarMonthReminderChip(entry: entry)
            } else {
                CalendarMonthEventChip(entry: entry)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
