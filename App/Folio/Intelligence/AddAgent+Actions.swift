import Foundation
import Planner

@available(iOS 27, macOS 27, *)
extension AddAgent {
    private enum LookupError: Error { case limitReached }

    func search(_ request: SearchAgenda.Arguments) async throws -> String {
        try Task.checkCancellation()
        searches += 1
        guard searches <= 4 else { throw LookupError.limitReached }
        guard let start = parse(request.day + " 00:00"),
              let end = clock.calendar.date(byAdding: .day, value: min(31, max(1, request.days ?? 1)), to: start)
        else { return "Invalid date. Use yyyy-MM-dd." }
        let interval = DateInterval(start: start, end: end)
        let query = request.titleContains ?? ""
        var lines: [String] = []
        await store.loadCalendarsIfNeeded()
        if store.eventAuthorization.allowsReading {
            for event in await store.backgroundEvents(in: interval)
            where query.isEmpty || event.title.localizedStandardContains(query) {
                let number = events.count + 1
                events[number] = event
                let date = clock.string(from: event.startDate)
                let finish = clock.string(from: event.endDate)
                lines.append("\(event.title.prefix(60)) | \(date) to \(finish) | eventNumber=\(number)")
                if lines.count == 8 { break }
            }
        } else { lines.append("Calendar access unavailable") }
        if store.reminderAuthorization.allowsReading {
            for reminder in await store.backgroundReminders(in: interval)
            where query.isEmpty || reminder.title.localizedStandardContains(query) {
                let date = reminder.dueDate.map(clock.string(from:)) ?? ""
                lines.append("Reminder \(date) \(reminder.title.prefix(60))")
                if lines.count >= 12 { break }
            }
        } else { lines.append("Reminders access unavailable") }
        return lines.isEmpty ? "No matches" : lines.joined(separator: "\n")
    }

    func schedule(_ request: ScheduleItem.Arguments) async throws -> String {
        guard let start = parse(request.start) else { return "Invalid start. Use yyyy-MM-dd HH:mm." }
        let end = request.end.flatMap(parse)
        if request.kind == "event", request.end != nil, (end ?? start) <= start { return "Invalid end." }
        if request.kind == "reminder" {
            return try await saveReminder(title: request.title, at: start)
        }
        return try await write {
            if store.eventAuthorization == .notDetermined {
                try await store.requestFullAccessToEvents()
            }
            try Task.checkCancellation()
            let event = try await EventIntentActions(store: store).createEvent(
                NewEventRequest(title: request.title, startDate: start, endDate: end, location: request.location)
            )
            let dates = (event.startDate..<event.endDate).formatted()
            return Message(
                text: event.title, symbol: "calendar", detail: dates,
                destination: .event(CalendarItemRequest(reference: event.reference, date: event.startDate))
            )
        }
    }

    func remindAfterCurrentEvent(_ reminder: CurrentEventReminder, now: Date) async throws {
        await store.loadCalendarsIfNeeded()
        if store.eventAuthorization == .notDetermined {
            try await store.requestFullAccessToEvents()
        }
        guard store.eventAuthorization.allowsReading else { throw PlannerIntentError.noCalendarAccess }
        let candidates = await store.backgroundEvents(in: DateInterval(start: now, duration: 1))
        try Task.checkCancellation()
        guard let end = reminder.endTime(in: candidates, at: now), end > .now else {
            messages.append(Message(text: String(localized: "SpecifyReminderTime", table: "Intelligence")))
            return
        }
        _ = try await saveReminder(title: reminder.title, at: end)
    }

    private func saveReminder(title: String, at start: Date) async throws -> String {
        guard start > .now else { return "Choose a future time." }
        return try await write {
            if store.reminderAuthorization == .notDetermined {
                _ = try await store.requestFullAccessToReminders()
            }
            try Task.checkCancellation()
            guard start > .now else { throw PlannerIntentError.invalidDates }
            let item = try await ReminderIntentActions(store: store).createReminder(
                NewReminderRequest(title: title, dueDate: start, alertAtDueTime: true)
            )
            let request = CalendarItemRequest(reference: item.reference, date: item.dueDate ?? start)
            return Message(
                text: item.title, symbol: "checklist", detail: item.dueDate?.formatted(),
                destination: .reminder(request)
            )
        }
    }

    func setAlarm(_ request: SetAlarm.Arguments) async throws -> String {
        guard let date = parse(request.time) else { return "Invalid time. Use yyyy-MM-dd HH:mm." }
        guard date > .now else { return "Choose a future time." }
        try Task.checkCancellation()
        guard !attemptedWrite else { return "Already attempted. Stop." }
        attemptedWrite = true
        let known = Set(alarms.alarms.map(\.id))
        switch await alarms.add(at: date, label: request.label ?? "") {
        case .scheduled:
            guard let alarm = alarms.alarms.first(where: { !known.contains($0.id) && $0.fireDate == date })
            else { return "Saved. Stop." }
            let detail = alarm.fireDate.formatted(date: .abbreviated, time: .shortened)
            messages.append(Message(text: alarm.title, symbol: "alarm", detail: detail, destination: .alarm(alarm)))
            return "Saved. Stop."
        case .denied:
            messages.append(Message(text: String(localized: "AlarmsDenied", table: "Intelligence")))
        case .pastDate:
            messages.append(Message(text: StandaloneAlarmComposerFailure.pastDate.message))
        case .failed:
            messages.append(Message(text: StandaloneAlarmComposerFailure.failed.message))
        }
        return "Failed. Stop."
    }

    func readNote(_ request: ReadNote.Arguments) async throws -> String {
        try Task.checkCancellation()
        searches += 1
        guard searches <= 4 else { throw LookupError.limitReached }
        let actions = NoteIntentActions(library: library)
        let note: NoteEntity?
        if let number = request.eventNumber {
            guard let event = events[number] else { return "Search first." }
            note = try await actions.existingEventNote(for: event)
        } else if let day = request.day, let date = parse(day + " 00:00") {
            note = try await actions.existingDailyNote(on: date)
        } else {
            return "Missing target."
        }
        guard let note else { return "No linked note." }
        return String(note.plainText.prefix(500))
    }

    func addNote(_ request: AddNote.Arguments) async throws -> String {
        guard !request.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return "Missing text." }
        let actions = NoteIntentActions(library: library)
        switch request.kind {
        case "event":
            guard let number = request.eventNumber, let event = events[number] else { return "Search first." }
            return try await write {
                let current = try await EventIntentActions(store: store).event(for: EventEntity(event))
                let note = try await actions.appendToEventNote(request.text, for: current, calendarStore: store)
                return Message(text: note.title, symbol: "note.text", detail: request.text, destination: .note(note))
            }
        case "daily":
            guard let day = request.day, let date = parse(day + " 00:00") else { return "Missing day." }
            return try await write {
                let note = try await actions.appendToDailyNote(request.text, on: date)
                return Message(text: note.title, symbol: "note.text", detail: request.text, destination: .note(note))
            }
        default:
            return try await write {
                let title = request.title ?? String(request.text.prefix(40))
                let note = try await actions.createNote(titled: title, text: request.text)
                return Message(text: note.title, symbol: "note.text", detail: request.text, destination: .note(note))
            }
        }
    }

    private func parse(_ value: String) -> Date? {
        guard let date = clock.date(from: value), clock.string(from: date) == value else { return nil }
        return date
    }

    private func write(_ action: () async throws -> Message) async throws -> String {
        try Task.checkCancellation()
        guard !attemptedWrite else { return "Already attempted. Stop." }
        attemptedWrite = true
        do {
            messages.append(try await action())
            return "Saved. Stop."
        } catch {
            if !Task.isCancelled { showFailure(error) }
            throw error
        }
    }
}
