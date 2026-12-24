import Planner
import SwiftUI

struct CalendarMonthPageView: View {
    @Environment(CalendarStore.self) var store
    @Environment(UndoCoordinator.self) var undoCoordinator
    @AppStorage(MonthSettings.showsWeekNumbersKey) private var showsWeekNumbers = false
    @AppStorage(TimelineSettings.compactsMultiDayEventsKey) private var compactsMultiDayEvents = false
    @ScaledMetric(relativeTo: .caption2) private var weekNumberWidth: CGFloat = 22
    let grid: MonthGrid
    let displayedWeekCount: Int
    let onSelectDay: (MonthDay) -> Void
    @State private var buckets = MonthDayBuckets.empty
    @State private var events: [CalendarEvent] = []
    @State private var weather = WeatherSnapshot.empty
    @State var eventsByEntryIdentifier: [String: CalendarEvent] = [:]
    @State var remindersByEntryIdentifier: [String: ReminderItem] = [:]
    @State var dropHandler = CalendarDropHandler()

    var body: some View {
        VStack(spacing: 0) {
            CalendarMonthWeekdayHeaderView(
                grid: grid, showsWeekNumbers: showsWeekNumbers, weekNumberWidth: weekNumberWidth
            )
            Divider()
            CalendarMonthWeekRowsLayout(displayedWeekCount: Double(displayedWeekCount)) {
                ForEach(grid.weeks) { week in
                    VStack(spacing: 0) {
                        CalendarMonthWeekRowView(
                            week: week,
                            buckets: buckets,
                            calendar: grid.calendar,
                            showsWeekNumber: showsWeekNumbers,
                            weekNumberWidth: weekNumberWidth,
                            onSelectDay: onSelectDay,
                            onDrop: drop
                        )
                        .frame(maxHeight: .infinity)
                        Divider()
                    }
                }
            }
            .clipped()
        }
        .environment(\.weatherSnapshot, weather)
        .reminderCompletion(undoCoordinator: undoCoordinator, remindersByEntryIdentifier: remindersByEntryIdentifier)
        .calendarDropDialogs(dropHandler)
        .eventActionsHost(events: events)
        .task(id: LoadKey(
            revision: store.contentRevision, span: grid.span, compactsMultiDayEvents: compactsMultiDayEvents
        )) {
            await load()
        }
        .loadsWeather(
            for: grid.dayIntervals, calendar: grid.calendar, events: events,
            detail: .daily, into: $weather
        )
    }

    private func load() async {
        guard let span = grid.span else { return }
        let currentGrid = grid
        async let loadedEvents = store.events(in: span)
        async let loadedReminders = store.reminders(in: span, calendar: currentGrid.calendar)
        let events = await loadedEvents
        let reminders = await loadedReminders
        guard !Task.isCancelled else { return }
        let content = await Self.buildPageContent(
            grid: currentGrid,
            events: events,
            reminders: reminders,
            groupsRemindersWithEvents: store.groupsRemindersWithEvents,
            compactsMultiDayEvents: compactsMultiDayEvents
        )
        guard !Task.isCancelled else { return }
        self.events = events
        eventsByEntryIdentifier = content.eventsByEntryIdentifier
        remindersByEntryIdentifier = content.remindersByEntryIdentifier
        buckets = content.buckets
    }

    @concurrent
    private nonisolated static func buildPageContent(
        grid: MonthGrid,
        events: [CalendarEvent],
        reminders: [ReminderItem],
        groupsRemindersWithEvents: Bool,
        compactsMultiDayEvents: Bool
    ) async -> PageContent {
        let eventsByEntryIdentifier = Dictionary(events.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let remindersByEntryIdentifier = Dictionary(timelineEntriesFor: reminders)
        let entries = AssociatedReminders.entries(
            events: events,
            reminders: reminders,
            calendar: grid.calendar,
            grouping: groupsRemindersWithEvents,
            compactsMultiDayEvents: compactsMultiDayEvents
        )
        let buckets = MonthDayBuckets(grid: grid, entries: entries)
        return PageContent(
            eventsByEntryIdentifier: eventsByEntryIdentifier,
            remindersByEntryIdentifier: remindersByEntryIdentifier,
            buckets: buckets
        )
    }

    private struct PageContent: Sendable {
        let eventsByEntryIdentifier: [String: CalendarEvent]
        let remindersByEntryIdentifier: [String: ReminderItem]
        let buckets: MonthDayBuckets
    }

    private struct LoadKey: Equatable {
        let revision: Int
        let span: DateInterval?
        let compactsMultiDayEvents: Bool
    }
}
