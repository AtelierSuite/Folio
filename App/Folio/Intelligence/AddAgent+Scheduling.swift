import Foundation
import Planner

@available(iOS 27, macOS 27, *)
extension AddAgent {
    struct Draft {
        let kind: String
        let title: String
        var length: TimeInterval?
        var location: String?

        var isReminder: Bool { kind == "reminder" }
    }

    func schedule(_ request: ScheduleItem.Arguments) async throws -> String {
        try countStep()
        guard let parsed = parse(request.start) else { return "Invalid start. Use yyyy-MM-dd HH:mm." }
        guard let start = keepingStatedClock(parsed) else { return "Start must be the clock time the user gave." }
        var draft = Draft(kind: request.kind, title: request.title, location: request.location)
        let stated = request.end?.trimmingCharacters(in: .whitespaces) ?? ""
        if !draft.isReminder, !stated.isEmpty {
            guard let end = end(stated, after: start) else { return "Invalid end. Use yyyy-MM-dd HH:mm." }
            guard end > start else {
                pose(String(localized: "EndNotAfterStart", table: "Intelligence"))
                throw LookupError.finished
            }
            draft.length = end.timeIntervalSince(start)
        } else if !draft.isReminder, let minutes = request.durationMinutes, minutes > 0 {
            draft.length = TimeInterval(minutes) * 60
        }
        if draft.isReminder, start <= .now {
            pose(String(localized: "TimePassed", table: "Intelligence"))
        } else {
            try await save(draft, at: start)
        }
        throw LookupError.finished
    }

    /// When the request spells out clock times such as 9:30, the start has to be one of them.
    /// A lone stated time replaces a different one from the model, in the half of the day the model chose.
    private func keepingStatedClock(_ start: Date) -> Date? {
        let text = request.folding(options: .widthInsensitive, locale: nil)
        let stated = text.matches(of: /(\d{1,2}):(\d{2})/).compactMap { match -> (hour: Int, minute: Int)? in
            guard let hour = Int(match.1), let minute = Int(match.2), hour < 24, minute < 60 else { return nil }
            return (hour, minute)
        }
        let time = clock.calendar.dateComponents([.hour, .minute], from: start)
        guard let hour = time.hour, let minute = time.minute, let only = stated.first else { return start }
        if stated.contains(where: { $0.hour % 12 == hour % 12 && $0.minute == minute }) { return start }
        guard stated.count == 1 else { return nil }
        let fixed = only.hour > 12 || hour < 12 ? only.hour : only.hour % 12 + 12
        return clock.calendar.date(bySettingHour: fixed, minute: only.minute, second: 0, of: start)
    }

    private func end(_ stated: String, after start: Date) -> Date? {
        if let full = parse(stated) { return full }
        guard let sameDay = parse("\(clock.string(from: start).prefix(10)) \(stated)") else { return nil }
        return sameDay >= start ? sameDay : clock.calendar.date(byAdding: .day, value: 1, to: sameDay)
    }

    func save(_ draft: Draft, at start: Date) async throws {
        guard draft.isReminder else {
            return try await write {
                if store.eventAuthorization == .notDetermined {
                    try await store.requestFullAccessToEvents()
                }
                try Task.checkCancellation()
                let event = try await EventIntentActions(store: store).createEvent(NewEventRequest(
                    title: draft.title, startDate: start, endDate: draft.length.map(start.addingTimeInterval),
                    location: draft.location
                ))
                let dates = (event.startDate..<event.endDate).formatted()
                return Message(
                    text: event.title, symbol: "calendar", detail: dates,
                    destination: .event(CalendarItemRequest(reference: event.reference, date: event.startDate))
                )
            }
        }
        try await write {
            if store.reminderAuthorization == .notDetermined {
                _ = try await store.requestFullAccessToReminders()
            }
            try Task.checkCancellation()
            guard start > .now else { throw PlannerIntentError.invalidDates }
            let item = try await ReminderIntentActions(store: store).createReminder(
                NewReminderRequest(title: draft.title, dueDate: start, alertAtDueTime: true)
            )
            let reference = CalendarItemRequest(reference: item.reference, date: item.dueDate ?? start)
            return Message(
                text: item.title, symbol: "checklist", detail: item.dueDate?.formatted(),
                destination: .reminder(reference)
            )
        }
    }
}
