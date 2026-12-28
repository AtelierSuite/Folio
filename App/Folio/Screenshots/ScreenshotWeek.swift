#if DEBUG && ATELIER_SCREENSHOTS && (targetEnvironment(simulator) || os(macOS))
import Planner
import SwiftUI

struct ScreenshotWeek: View {
    private let calendar = Calendar.current
    @State private var showsEvent = ScreenshotStage.requested == .event
    private let samples = ScreenshotSamples.current
    private var monday: Date {
        calendar.date(from: DateComponents(year: 2027, month: 5, day: 17)) ?? .distantPast
    }

    @State private var navigation = CalendarNavigation()

    var body: some View {
        let stage = ScreenshotStage.requested
        let day = stage == .day
        let days = TimelineDays(startingOn: monday, count: day ? 1 : 5, calendar: calendar)
        NavigationStack {
            Group {
                if stage == .month {
                    month
                } else {
                    CalendarTimelineView(
                        layout: TimelineLayoutEngine(days: days).layout(entries),
                        pages: TimelinePages(single: days),
                        position: .constant(ScrollPosition(id: monday)),
                        hourHeight: 59,
                        initialHour: 7.75
                    )
                }
            }
            .navigationTitle(day ? monday.formatted(.dateTime.month(.wide).day().weekday(.wide))
                : monday.formatted(.dateTime.year().month(.wide)))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
        }
        .sheet(isPresented: $showsEvent) { detail }
    }

    private var month: some View {
        let grid = MonthGrid(containing: monday, calendar: calendar)
        let schedule = entries.enumerated().map { index, entry in
            var shifted = entry
            let offset = [-14, -7, 0, 7][index % 4]
            shifted.start = calendar.date(byAdding: .day, value: offset, to: entry.start) ?? entry.start
            shifted.end = calendar.date(byAdding: .day, value: offset, to: entry.end) ?? entry.end
            return shifted
        }
        let buckets = MonthDayBuckets(grid: grid, entries: schedule)
        return VStack(spacing: 0) {
            CalendarMonthWeekdayHeaderView(grid: grid, showsWeekNumbers: false, weekNumberWidth: 22)
            Divider()
            CalendarMonthWeekRowsLayout(displayedWeekCount: Double(grid.weeks.count)) {
                ForEach(grid.weeks) { week in
                    VStack(spacing: 0) {
                        CalendarMonthWeekRowView(
                            week: week, buckets: buckets, calendar: calendar, showsWeekNumber: false,
                            weekNumberWidth: 22, onSelectDay: { _ in }, onDrop: { _, _, _ in false }
                        )
                        Divider()
                    }
                }
            }
        }
        .environment(navigation)
    }

    @ViewBuilder
    private var detail: some View {
        if let entry = entries.first(where: { $0.title == samples.countdown.title }),
           let sample = samples.calendars.first(where: { $0.key == samples.countdown.calendar }) {
            let reference = CalendarItemReference(
                externalIdentifier: nil, localIdentifier: "tea", calendarIdentifier: sample.key,
                title: entry.title, startDate: entry.start
            )
            let japanese = Locale.preferredLanguages.first?.hasPrefix("ja") == true
            let notes = japanese
                ? "5番教室で文化祭のメニューを決めます。ヒフミがロールケーキを持ってくるので、私は紅茶を二種類用意します。"
                : "Meet in Classroom 5 to choose the festival menu. "
                    + "Hifumi is bringing a roll cake. I’ll bring two teas to try with it."
            let event = CalendarEvent(
                reference: reference, calendarIdentifier: sample.key, title: entry.title, location: entry.location,
                notes: notes, startDate: entry.start, endDate: entry.end, color: sample.color
            )
            let source = PlannerCalendar(
                id: sample.key, title: sample.title, kind: .event, color: sample.color,
                sourceIdentifier: "club", sourceTitle: "Schale", sourceType: .local, isReadOnly: false
            )
            NavigationStack {
                Form {
                    EventDetailHeader(event: event, recurrence: nil, eventCalendar: source)
                    EventDetailInfoSection(event: event, draft: nil)
                }
                .formStyle(.grouped)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(role: .close) { showsEvent = false }
                    }
                }
                .navigationTitle(String(localized: "Detail.Title", table: "EventEditor"))
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
            }
            #if os(macOS)
            .frame(width: 480, height: 380)
            #else
            .presentationDetents([.medium])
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
