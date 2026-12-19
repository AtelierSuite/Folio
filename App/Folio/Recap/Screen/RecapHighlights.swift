import Planner
import SwiftUI

struct RecapHighlights: View {
    let summary: RecapSummary
    @State private var showsCompleted = false
    @State private var showsEvents = false

    var body: some View {
        let completed = summary.recap.completedReminders.reversed()
        let events = summary.recap.events
        if !completed.isEmpty {
            Section(String(localized: "Summary.Done", table: "Recap")) {
                ForEach(Array(completed.prefix(showsCompleted ? completed.count : 3))) { reminder in
                    Label {
                        Text(reminder.title)
                    } icon: {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                    }
                }
                moreButton(completed.count - 3, expanded: $showsCompleted)
            }
        }
        if !events.isEmpty {
            Section(String(localized: "Summary.Events", table: "Recap")) {
                ForEach(showsEvents ? events : summary.highlights) { event in
                    RecapEventRow(event: event)
                }
                moreButton(events.count - 3, expanded: $showsEvents)
            }
        }
    }

    @ViewBuilder private func moreButton(_ count: Int, expanded: Binding<Bool>) -> some View {
        if count > 0 {
            Button(
                expanded.wrappedValue
                    ? String(localized: "Summary.Less", table: "Recap")
                    : String(localized: "Summary.More \(count)", table: "Recap")
            ) {
                withAnimation { expanded.wrappedValue.toggle() }
            }
        }
    }
}

struct RecapEventRow: View {
    let event: CalendarEvent

    var body: some View {
        HStack(spacing: 12) {
            Text(event.isAllDay
                ? String(localized: "AllDay", table: "Timeline")
                : event.startDate.formatted(date: .omitted, time: .shortened))
                .monospacedDigit()
                .foregroundStyle(.secondary)
            Capsule().fill(event.color.color).frame(width: 4, height: 18)
            Text(event.title)
        }
        .accessibilityElement(children: .combine)
    }
}
