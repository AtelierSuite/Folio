import Foundation

enum AgendaDialogText {
    static let spokenEventLimit = 5

    static func nothingNext() -> String {
        IntentStrings.string("Dialog.NothingNext")
    }

    static func upNext(_ event: CalendarEvent, now: Date, calendar: Calendar) -> String {
        if event.startDate <= now {
            let end = IntentDateText.time(event.endDate, now: now, calendar: calendar)
            return IntentStrings.string("Dialog.HappeningNow \(event.title) \(end)")
        }
        let start = IntentDateText.time(event.startDate, now: now, calendar: calendar)
        return IntentStrings.string("Dialog.UpNext \(event.title) \(start)")
    }

    static func todayClear() -> String {
        IntentStrings.string("Dialog.TodayClear")
    }

    static func clear(on date: Date, isToday: Bool, calendar: Calendar) -> String {
        isToday ? todayClear() : IntentStrings.string("Dialog.DayClear \(IntentDateText.day(date, calendar: calendar))")
    }

    static func today(events: [CalendarEvent], reminders: [ReminderItem], now: Date, calendar: Calendar) -> String {
        guard !events.isEmpty || !reminders.isEmpty else { return todayClear() }
        return sentences(
            noEvents: IntentStrings.string("Dialog.TodayNoEvents"),
            eventList: { IntentStrings.string("Dialog.TodayEvents \($0)") },
            events: events.map { spokenItem(for: $0, now: now, calendar: calendar) },
            reminders: reminders
        )
    }

    static func day(_ date: Date, events: [CalendarEvent], reminders: [ReminderItem], calendar: Calendar) -> String {
        guard !events.isEmpty || !reminders.isEmpty else { return clear(on: date, isToday: false, calendar: calendar) }
        let dayText = IntentDateText.day(date, calendar: calendar)
        return sentences(
            noEvents: IntentStrings.string("Dialog.DayNoEvents \(dayText)"),
            eventList: { IntentStrings.string("Dialog.DayEvents \(dayText) \($0)") },
            events: events.map { spokenItem(for: $0, now: date, calendar: calendar) },
            reminders: reminders
        )
    }

    private static func sentences(
        noEvents: String,
        eventList: (String) -> String,
        events: [String],
        reminders: [ReminderItem]
    ) -> String {
        var sentences: [String] = []
        if events.isEmpty {
            sentences.append(noEvents)
        } else {
            sentences.append(eventList(events.prefix(spokenEventLimit).formatted(.list(type: .and))))
            if events.count > spokenEventLimit {
                sentences.append(IntentStrings.string("Dialog.TodayMoreEvents \(events.count - spokenEventLimit)"))
            }
        }
        if !reminders.isEmpty {
            let list = reminders.prefix(spokenEventLimit).map(\.title).formatted(.list(type: .and))
            sentences.append(IntentStrings.string("Dialog.TodayReminders \(list)"))
        }
        return sentences.joined(separator: " ")
    }

    private static func spokenItem(for event: CalendarEvent, now: Date, calendar: Calendar) -> String {
        guard !event.isAllDay else { return event.title }
        let time = IntentDateText.time(event.startDate, now: now, calendar: calendar)
        return IntentStrings.string("Dialog.EventAtTime \(event.title) \(time)")
    }
}
