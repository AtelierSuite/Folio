import Foundation

/// Loads a day's recap from the calendars and lists shown in Folio, following the active Focus filter.
public struct RecapLoader: Sendable {
    private let source: any CalendarDataSource
    private let events: EventLookup
    private let visibilityStorage: CalendarVisibilityStorage
    private let focusFilterStorage: FocusFilterStorage
    private let calendar: Calendar

    public init(
        source: any CalendarDataSource = EventKitDataSource.shared,
        visibilityStorage: CalendarVisibilityStorage = CalendarVisibilityStorage(),
        focusFilterStorage: FocusFilterStorage = FocusFilterStorage(),
        calendar: Calendar = .autoupdatingCurrent
    ) {
        self.source = source
        events = EventLookup(source: source, visibilityStorage: visibilityStorage, calendar: calendar)
        self.visibilityStorage = visibilityStorage
        self.focusFilterStorage = focusFilterStorage
        self.calendar = calendar
    }

    public func day(_ date: Date) async -> RecapDay {
        await load(date, includingTomorrow: false).recap
    }

    public func summary(_ date: Date) async -> RecapSummary {
        await load(date, includingTomorrow: true)
    }

    private func load(_ date: Date, includingTomorrow: Bool) async -> RecapSummary {
        let start = calendar.startOfDay(for: date)
        guard let day = calendar.dateInterval(of: .day, for: start) else {
            let empty = RecapDay(day: DateInterval(start: start, duration: 86_400))
            return RecapSummary(recap: empty, tomorrow: [], timedReminders: [])
        }
        let tomorrow = includingTomorrow ? calendar.dateInterval(of: .day, for: day.end) : nil
        let interval = DateInterval(start: start, end: tomorrow?.end ?? day.end)
        if Task.isCancelled {
            return RecapSummary(recap: RecapDay(day: day), tomorrow: [], timedReminders: [])
        }
        let focus = focusFilterStorage.activeFilter
        let hiddenLists = visibilityStorage.hiddenCalendarIdentifiers
        async let fetchedEvents = events.visibleEvents(in: interval)
        async let incomplete = source.incompleteReminders()
        async let completed = source.completedReminders(in: day)
        let shownEvents = EventDuplicateDetector(calendar: calendar)
            .groups(in: await fetchedEvents.filter { focus.showsEvent(inCalendar: $0.calendarIdentifier) })
            .map(\.primary)
        let isShown: (ReminderItem) -> Bool = {
            !hiddenLists.contains($0.listIdentifier) && focus.showsReminder(inList: $0.listIdentifier)
        }
        let open = await incomplete.filter(isShown)
        let recap = RecapDay(
            day: day,
            events: shownEvents.filter { $0.overlaps(day) }.sorted(by: Self.isOrderedBefore),
            openReminders: open.filter { $0.isDue(before: day.end) }.sorted(by: Self.isDueBefore),
            completedReminders: await completed.filter { isShown($0) && $0.isCompleted }
                .sorted { ($0.completionDate ?? .distantPast) < ($1.completionDate ?? .distantPast) }
        )
        let nextEvents = tomorrow.map { interval in
            shownEvents.filter { $0.overlaps(interval) && $0.userStatus != .declined }
                .sorted(by: Self.isOrderedBefore)
        } ?? []
        return RecapSummary(
            recap: recap,
            tomorrow: nextEvents,
            timedReminders: open.filter(\.hasDueTime).compactMap(\.dueDate)
        )
    }

    private static func isOrderedBefore(_ first: CalendarEvent, _ second: CalendarEvent) -> Bool {
        if first.isAllDay != second.isAllDay {
            return first.isAllDay
        }
        return (first.startDate, first.endDate, first.title) < (second.startDate, second.endDate, second.title)
    }

    private static func isDueBefore(_ first: ReminderItem, _ second: ReminderItem) -> Bool {
        (first.dueDate ?? .distantFuture, first.title) < (second.dueDate ?? .distantFuture, second.title)
    }
}
