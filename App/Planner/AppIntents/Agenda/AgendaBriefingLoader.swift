import Foundation

public struct AgendaBriefingLoader: Sendable {
    static let upNextHorizon: TimeInterval = 7 * 86_400
    static let followingLimit = 2

    private let events: EventLookup
    private let reminders: ReminderLookup
    private let focusFilterStorage: FocusFilterStorage
    private let calendar: Calendar

    public init(
        source: any CalendarDataSource = EventKitDataSource.shared,
        visibilityStorage: CalendarVisibilityStorage = CalendarVisibilityStorage(),
        focusFilterStorage: FocusFilterStorage = FocusFilterStorage(),
        calendar: Calendar = .current
    ) {
        events = EventLookup(source: source, visibilityStorage: visibilityStorage, calendar: calendar)
        reminders = ReminderLookup(source: source, visibilityStorage: visibilityStorage)
        self.focusFilterStorage = focusFilterStorage
        self.calendar = calendar
    }

    /// The ongoing or next timed event this week, and the couple after it.
    public func upNext(at now: Date = .now) async -> AgendaBriefing {
        let upcoming = await events.visibleEvents(in: DateInterval(start: now, duration: Self.upNextHorizon))
            .filter { !$0.isAllDay && $0.endDate > now }
        guard let next = upcoming.first else {
            return AgendaBriefing(events: [], dialog: AgendaDialogText.nothingNext())
        }
        return AgendaBriefing(
            events: Array(upcoming.prefix(1 + Self.followingLimit)),
            dialog: AgendaDialogText.upNext(next, now: now, calendar: calendar)
        )
    }

    /// Everything on today's calendar, with the open reminders due today.
    public func today(at now: Date = .now) async -> AgendaBriefing {
        await day(now, now: now)
    }

    /// Everything on the calendar on the day containing `date`, with the open reminders due that day;
    /// for today, overdue open reminders too, as they still need doing. Follows the active Focus filter like the app.
    public func day(_ date: Date, now: Date = .now) async -> AgendaBriefing {
        let isToday = calendar.isDate(date, inSameDayAs: now)
        guard let day = calendar.dateInterval(of: .day, for: date) else {
            let dialog = AgendaDialogText.clear(on: date, isToday: isToday, calendar: calendar)
            return AgendaBriefing(events: [], dialog: dialog)
        }
        let focus = focusFilterStorage.activeFilter
        let dayEvents = await events.visibleEvents(in: day)
            .filter { focus.showsEvent(inCalendar: $0.calendarIdentifier) }
        let dueReminders = await reminders.visibleReminders(now: now)
            .filter { !$0.isCompleted && (isToday ? $0.isDue(before: day.end) : $0.isDue(in: day)) }
            .filter { focus.showsReminder(inList: $0.listIdentifier) }
        let dialog = isToday
            ? AgendaDialogText.today(events: dayEvents, reminders: dueReminders, now: now, calendar: calendar)
            : AgendaDialogText.day(day.start, events: dayEvents, reminders: dueReminders, calendar: calendar)
        return AgendaBriefing(events: dayEvents, reminders: dueReminders, dialog: dialog)
    }

    /// The meeting with a link that starts or started closest to now, among those not yet over.
    public func nextMeeting(at now: Date = .now) async -> CalendarEvent? {
        await closestEvent(at: now) { $0.meetingLink != nil }
    }

    /// The event Maps can route to that starts or started closest to now, among those not yet over.
    public func nextEventWithPlace(at now: Date = .now) async -> CalendarEvent? {
        await closestEvent(at: now) { EventDirections.url(for: $0) != nil }
    }

    private func closestEvent(at now: Date, matching isMatch: (CalendarEvent) -> Bool) async -> CalendarEvent? {
        await events.visibleEvents(in: DateInterval(start: now, duration: Self.upNextHorizon))
            .filter { !$0.isAllDay && $0.endDate > now && isMatch($0) }
            .min { abs($0.startDate.timeIntervalSince(now)) < abs($1.startDate.timeIntervalSince(now)) }
    }
}
