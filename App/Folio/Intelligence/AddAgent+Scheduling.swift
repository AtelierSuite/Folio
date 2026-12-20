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
        var draft = Draft(kind: request.kind, title: request.title, location: request.location)
        let stated = request.end?.trimmingCharacters(in: .whitespaces) ?? ""
        let finish = draft.isReminder || stated.isEmpty ? nil : end(stated, after: parsed)
        guard let start = StatedClock.start(in: self.request, proposed: parsed, end: finish, calendar: clock.calendar)
        else { return "Start must be the clock time the user gave." }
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
