import Foundation
import FoundationModels
import Planner

@available(iOS 27, macOS 27, *)
extension AddAgent {
    enum LookupError: Error {
        case limitReached
        case finished
        case notEventTimed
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
            let matches = await store.backgroundEvents(in: interval)
                .filter { query.isEmpty || $0.title.localizedStandardContains(query) }
            for event in matches.prefix(8) {
                let number = events.count + 1
                events[number] = event
                lines.append("\(event.title.prefix(60)) | \(span(of: event)) | eventNumber=\(number)")
            }
            if matches.count > 8 { lines.append(Self.omissionNote(matches.count - 8, "events")) }
        } else { lines.append("Calendar access unavailable") }
        if store.reminderAuthorization.allowsReading {
            let matches = await store.backgroundReminders(in: interval)
                .filter { query.isEmpty || $0.title.localizedStandardContains(query) }
            for reminder in matches.prefix(4) {
                let date = reminder.dueDate.map(clock.string(from:)) ?? ""
                lines.append("Reminder \(date) \(reminder.title.prefix(60))")
            }
            if matches.count > 4 { lines.append(Self.omissionNote(matches.count - 4, "reminders")) }
        } else { lines.append("Reminders access unavailable") }
        return lines.isEmpty ? "No matches" : lines.joined(separator: "\n")
    }

    private static func omissionNote(_ count: Int, _ kind: String) -> String {
        "\(count) more \(kind) not listed. Tell the user the list is incomplete, or search fewer days."
    }

    private func span(of event: CalendarEvent) -> String {
        let start = clock.string(from: event.startDate)
        if event.isAllDay { return "\(start.prefix(10)) all day" }
        let end = clock.string(from: event.endDate)
        return "\(start) to \(end.prefix(10) == start.prefix(10) ? end.suffix(5) : end[...])"
    }

    func clockTools(for input: String) -> [any Tool] {
        if answeringAlarm { return [SetAlarm(agent: self)] }
        return [ScheduleItem(agent: self)] + (mentionsAlarm(input) ? [SetAlarm(agent: self)] : [])
    }

    func setAlarm(_ request: SetAlarm.Arguments) async throws -> String {
        try countStep()
        guard let date = parse(request.time) else { return "Invalid time. Use yyyy-MM-dd HH:mm." }
        answeringAlarm = true
        guard date > .now else {
            pose(String(localized: "TimePassed", table: "Intelligence"))
            throw LookupError.finished
        }
        await ring(at: date, label: request.label ?? "")
        throw LookupError.finished
    }

    func ring(at date: Date, label: String) async {
        attemptedWrite = true
        #if DEBUG && targetEnvironment(simulator)
        if UserDefaults.standard.object(forKey: "SchedulingTestCount") != nil {
            messages.append(Message(text: String(localized: "AlarmsDenied", table: "Intelligence")))
            return
        }
        #endif
        guard alarms.isSupported else { return showFailure(LookupError.finished) }
        let known = Set(alarms.alarms.map(\.id))
        switch await alarms.add(at: date, label: label) {
        case .scheduled:
            let minute = Calendar.current.dateInterval(of: .minute, for: date)?.start
            if let alarm = alarms.alarms.first(where: { !known.contains($0.id) && $0.fireDate == minute }) {
                let detail = alarm.fireDate.formatted(date: .abbreviated, time: .shortened)
                messages.append(Message(text: alarm.title, symbol: "alarm", detail: detail, destination: .alarm(alarm)))
            } else {
                messages.append(Message(text: String(localized: "RequestFailed", table: "Intelligence")))
            }
        case .denied:
            messages.append(Message(text: String(localized: "AlarmsDenied", table: "Intelligence")))
        case .pastDate:
            messages.append(Message(text: StandaloneAlarmComposerFailure.pastDate.message))
        case .failed:
            messages.append(Message(text: StandaloneAlarmComposerFailure.failed.message))
        }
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
        try countStep()
        guard !request.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return "Missing text." }
        let actions = NoteIntentActions(library: library)
        switch request.kind {
        case "event":
            guard let number = request.eventNumber, let event = events[number] else { return "Search first." }
            return try await writeAndFinish {
                let current = try await EventIntentActions(store: store).event(for: EventEntity(event))
                let note = try await actions.appendToEventNote(request.text, for: current, calendarStore: store)
                return Message(text: note.title, symbol: "note.text", detail: request.text, destination: .note(note))
            }
        case "daily":
            guard let day = request.day, let date = parse(day + " 00:00") else { return "Missing day." }
            return try await writeAndFinish {
                let note = try await actions.appendToDailyNote(request.text, on: date)
                return Message(text: note.title, symbol: "note.text", detail: request.text, destination: .note(note))
            }
        default:
            return try await writeAndFinish {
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

    func write(_ action: () async throws -> Message) async throws {
        try Task.checkCancellation()
        guard !settled else { throw LookupError.finished }
        attemptedWrite = true
        do {
            messages.append(try await action())
        } catch {
            if !Task.isCancelled { showFailure(error) }
            throw error
        }
    }

    private func writeAndFinish(_ action: () async throws -> Message) async throws -> String {
        try await write(action)
        throw LookupError.finished
    }

    func showFailure(_ error: Error) {
        let cause = (error as? LanguageModelSession.ToolCallError)?.underlyingError ?? error
        if let intentError = cause as? PlannerIntentError {
            messages.append(Message(text: String(localized: intentError.localizedStringResource)))
        } else {
            messages.append(Message(text: String(localized: "RequestFailed", table: "Intelligence")))
        }
    }

    func mentionsAlarm(_ input: String) -> Bool {
        let text = input.lowercased()
        return text.contains(/alarm|wake|アラーム|目覚まし|起こして|闹钟|鬧鐘|叫我起|叫醒|알람|깨워/)
            || text.contains(/réveil|wecker|weck mich|sveglia|wekker|wek me|báo thức|đánh thức/)
    }
}
