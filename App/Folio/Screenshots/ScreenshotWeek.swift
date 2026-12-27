#if DEBUG && ATELIER_SCREENSHOTS && (targetEnvironment(simulator) || os(macOS))
import Planner
import SwiftUI

struct ScreenshotWeek: View {
    private let calendar = Calendar.current
    private let samples = ScreenshotSamples.current
    private var monday: Date {
        calendar.date(from: DateComponents(year: 2027, month: 5, day: 17)) ?? .distantPast
    }

    var body: some View {
        let days = TimelineDays(startingOn: monday, count: 5, calendar: calendar)
        NavigationStack {
            CalendarTimelineView(
                layout: TimelineLayoutEngine(days: days).layout(entries),
                pages: TimelinePages(single: days),
                position: .constant(ScrollPosition(id: monday)),
                hourHeight: 59,
                initialHour: 7.75
            )
            .navigationTitle(monday.formatted(.dateTime.year().month(.wide)))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
        }
    }

    private var entries: [TimelineEntry] {
        let colors = Dictionary(uniqueKeysWithValues: samples.calendars.map { ($0.key, TimelineColor($0.color)) })
        return samples.events.enumerated().compactMap { index, event in
            let offset = DateComponents(day: event.day, hour: event.hour, minute: event.minute)
            guard let start = calendar.date(byAdding: offset, to: monday),
                  let color = colors[event.calendar] else { return nil }
            return TimelineEntry(
                id: "event-\(index)", title: event.title, start: start,
                end: start.addingTimeInterval(event.hours * 3600),
                isAllDay: event.isAllDay, timeZone: calendar.timeZone, color: color,
                location: event.location
            )
        }
    }
}
#endif
