import Foundation
import FoundationModels
import Planner

@available(iOS 27, macOS 27, *)
extension AddAgent {
    struct PendingItem {
        let kind: String
        let title: String
        let length: TimeInterval?
        let location: String?
        let options: [CurrentEvents.Option]
    }

    func schedule(_ request: ScheduleItem.Arguments) async throws -> String {
        try countStep()
        guard let start = parse(request.start) else { return "Invalid start. Use yyyy-MM-dd HH:mm." }
        let stated = request.end.flatMap { parse($0) ?? parse("\(request.start.prefix(10)) \($0)") }
        let length = request.durationMinutes.map { TimeInterval($0) * 60 } ?? stated?.timeIntervalSince(start)
        if request.kind == "event", request.end != nil || length != nil, (length ?? 0) <= 0 { return "Invalid end." }
        if !answering, let options = optionsToAsk(about: start) {
            pending = PendingItem(
                kind: request.kind, title: request.title, length: length, location: request.location,
                options: options
            )
            let titles = options.map(\.title)
            let question = titles.count == 1
                ? String(localized: "ConfirmEvent \(titles[0])", table: "Intelligence")
                : String(localized: "WhichEvent \(titles.formatted(.list(type: .or)))", table: "Intelligence")
            asked = true
            messages.append(Message(text: question))
            throw LookupError.finished
        }
        return try await save(request.kind, title: request.title, start: start, length: length, at: request.location)
    }

    private func optionsToAsk(about start: Date) -> [CurrentEvents.Option]? {
        switch CurrentEvents.reference(for: start, among: Array(events.values), at: .now, request: request) {
        case .clear: nil
        case .choose(let options): options
        case .confirm(let option): [option]
        }
    }

    func choice(from answer: String, for item: PendingItem) async throws -> CurrentEvents.Option? {
        let named = item.options.filter { answer.localizedStandardContains($0.title) }
        guard named.count != 1 else { return named[0] }
        guard !answer.contains(where: \.isNumber) else { return nil }
        let instructions = String(localized: "Choice", table: "IntelligencePrompts")
        let none = String(localized: "Choice.None", table: "IntelligencePrompts")
        let choices = DynamicGenerationSchema(name: "Event", anyOf: item.options.map(\.title) + [none])
        let root = DynamicGenerationSchema(name: "Choice", properties: [.init(name: "event", schema: choices)])
        let schema = try GenerationSchema(root: root, dependencies: [])
        let response = try await LanguageModelSession(instructions: instructions).respond(to: answer, schema: schema)
        let title = try response.content.value(String.self, forProperty: "event")
        return item.options.first { $0.title == title }
    }

    func save(_ item: PendingItem, at option: CurrentEvents.Option) async throws {
        try Task.checkCancellation()
        _ = try await save(item.kind, title: item.title, start: option.time, length: item.length, at: item.location)
        throw PlannerIntentError.invalidDates
    }

    private func save(
        _ kind: String, title: String, start: Date, length: TimeInterval?, at location: String?
    ) async throws -> String {
        guard kind == "reminder" else {
            return try await write {
                if store.eventAuthorization == .notDetermined {
                    try await store.requestFullAccessToEvents()
                }
                try Task.checkCancellation()
                let end = length.map(start.addingTimeInterval)
                let event = try await EventIntentActions(store: store).createEvent(
                    NewEventRequest(title: title, startDate: start, endDate: end, location: location)
                )
                let dates = (event.startDate..<event.endDate).formatted()
                return Message(
                    text: event.title, symbol: "calendar", detail: dates,
                    destination: .event(CalendarItemRequest(reference: event.reference, date: event.startDate))
                )
            }
        }
        guard start > .now else { return "That time has passed. Choose one after \(clock.string(from: .now))." }
        return try await write {
            if store.reminderAuthorization == .notDetermined {
                _ = try await store.requestFullAccessToReminders()
            }
            try Task.checkCancellation()
            guard start > .now else { throw PlannerIntentError.invalidDates }
            let item = try await ReminderIntentActions(store: store).createReminder(
                NewReminderRequest(title: title, dueDate: start, alertAtDueTime: true)
            )
            let reference = CalendarItemRequest(reference: item.reference, date: item.dueDate ?? start)
            return Message(
                text: item.title, symbol: "checklist", detail: item.dueDate?.formatted(),
                destination: .reminder(reference)
            )
        }
    }
}
