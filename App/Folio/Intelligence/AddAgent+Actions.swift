import Foundation
import Planner

@available(iOS 27, macOS 27, *)
extension AddAgent {
    enum LookupError: Error {
        case limitReached
        case finished
    }

    func countStep() throws {
        try Task.checkCancellation()
        guard !settled else { throw LookupError.finished }
        steps += 1
        guard steps <= 8 else { throw LookupError.limitReached }
    }

    func search(_ request: SearchAgenda.Arguments) async throws -> String {
        try countStep()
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
            var happening = 0
            for event in await store.backgroundEvents(in: interval)
            where query.isEmpty || event.title.localizedStandardContains(query) {
                let number = events.count + 1
                events[number] = event
                if CurrentEvents.isHappening(event, at: .now) { happening += 1 }
                lines.append("\(event.title.prefix(60)) | \(span(of: event)) | eventNumber=\(number)")
                if lines.count == 8 { break }
            }
            if saving, interval.contains(.now) { lines.append(happeningNote(happening)) }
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

    private func span(of event: CalendarEvent) -> String {
        let start = clock.string(from: event.startDate)
        if event.isAllDay { return "\(start.prefix(10)) all day" }
        let end = clock.string(from: event.endDate)
        let happening = CurrentEvents.isHappening(event, at: .now) ? " | happening now" : ""
        return "\(start) to \(end.prefix(10) == start.prefix(10) ? end.suffix(5) : end[...])\(happening)"
    }

    private func happeningNote(_ count: Int) -> String {
        switch count {
        case 0: "Note: no event is happening now."
        case 1: "Note: 1 event is happening now."
        default: "Note: \(count) events are happening now."
        }
    }

    func setAlarm(_ request: SetAlarm.Arguments) async throws -> String {
        try countStep()
        guard let date = parse(request.time) else { return "Invalid time. Use yyyy-MM-dd HH:mm." }
        guard date > .now else { return "Choose a future time." }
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

    func parse(_ value: String) -> Date? {
        guard let date = clock.date(from: value), clock.string(from: date) == value else { return nil }
        return date
    }

    func write(_ action: () async throws -> Message) async throws -> String {
        try Task.checkCancellation()
        guard !settled else { throw LookupError.finished }
        attemptedWrite = true
        do {
            messages.append(try await action())
        } catch {
            if !Task.isCancelled { showFailure(error) }
            throw error
        }
        throw LookupError.finished
    }
}
