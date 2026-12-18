import Planner
import SwiftUI

struct CalendarMonthBarView: View {
    @Environment(\.eventActions) private var actions
    let bar: MonthWeekLayout.Bar
    let days: [MonthDay]
    let dropTarget: (MonthDay) -> Binding<Bool>
    let onDrop: (CalendarItemDragPayload, MonthDay, CGRect) -> Bool

    var body: some View {
        if days.count == 1 || bar.entry.kind == .reminder, let day = days.first {
            CalendarMonthEntryChip(entry: bar.entry)
                .eventInteractions(for: bar.entry, actions: actions)
                .calendarMonthDraggable(bar.entry, from: day.date)
                .calendarMonthDropDestination(isTargeted: dropTarget(day)) { payload, frame in
                    onDrop(payload, day, frame)
                }
        } else {
            CalendarMonthEntryChip(entry: bar.entry)
                .allowsHitTesting(false)
                .overlay { dayHandles }
                .eventInteractions(for: bar.entry, actions: actions)
        }
    }

    /// One handle a day, so a drag moves the entry from the day it was picked up on.
    private var dayHandles: some View {
        HStack(spacing: 0) {
            ForEach(days) { day in
                Color.clear
                    .contentShape(.rect)
                    .calendarMonthDraggable(bar.entry, from: day.date) {
                        CalendarMonthEntryChip(entry: bar.entry)
                            .frame(width: 120, height: 18)
                    }
                    .calendarMonthDropDestination(isTargeted: dropTarget(day)) { payload, frame in
                        onDrop(payload, day, frame)
                    }
            }
        }
    }
}

private extension View {
    @ViewBuilder
    func eventInteractions(for entry: TimelineEntry, actions: EventActions?) -> some View {
        if let actions, let event = actions.event(for: entry) {
            eventInteractions(event, actions: actions, placement: .monthCell)
        } else {
            self
        }
    }
}
