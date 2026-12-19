import Foundation
import FoundationModels
import Planner

@available(iOS 27, macOS 27, *)
extension AddAgent {
    struct Anchor {
        let boundary: EventReference.Boundary
        let offsetMinutes: Int
    }

    struct PendingChoice {
        let draft: Draft
        let anchor: Anchor
        let options: [CalendarEvent]
        var repeated = false
    }

    enum ChoiceReply {
        case event(CalendarEvent)
        case unclear
        case other
    }

    func countsFromEvent() async throws -> Bool {
        let labels = [
            String(localized: "Basis.Event", table: "IntelligencePrompts"),
            String(localized: "Basis.Own", table: "IntelligencePrompts")
        ]
        let choices = DynamicGenerationSchema(name: "Basis", anyOf: labels)
        let root = DynamicGenerationSchema(name: "Timing", properties: [.init(name: "basis", schema: choices)])
        let schema = try GenerationSchema(root: root, dependencies: [])
        let session = LanguageModelSession(instructions: String(localized: "Basis", table: "IntelligencePrompts"))
        let label = try await session.respond(to: request, schema: schema).content
            .value(String.self, forProperty: "basis")
        return label == labels[0]
    }

    func scheduleAroundEvent(_ request: ScheduleAroundEvent.Arguments) async throws -> String {
        try countStep()
        var draft = Draft(kind: request.kind, title: request.title)
        let statesAmount = self.request.contains(where: \.isNumber)
        if !draft.isReminder, statesAmount, let minutes = request.durationMinutes, minutes > 0 {
            draft.length = TimeInterval(minutes) * 60
        }
        let minutes = request.offset == "exact" || !statesAmount ? 0 : abs(request.minutes)
        let anchor = Anchor(
            boundary: EventReference.Boundary(rawValue: request.boundary) ?? .end,
            offsetMinutes: request.offset == "earlier" ? -minutes : minutes
        )
        let events = try await upcomingEvents()
        let reference = reference(for: request, among: events)
        switch reference.resolve(in: events, at: .now) {
        case .event(let event):
            try await place(draft, anchor, on: event)
        case .choose(let options):
            ask(PendingChoice(draft: draft, anchor: anchor, options: options))
        case .unmatched(let candidates):
            ask(PendingChoice(draft: draft, anchor: anchor, options: Array(candidates.prefix(5))))
        case .missing:
            pose(String(localized: reference == .current ? "NoCurrentEvent" : "EventNotFound", table: "Intelligence"))
        }
        throw LookupError.finished
    }

    private func reference(
        for request: ScheduleAroundEvent.Arguments, among events: [CalendarEvent]
    ) -> EventReference {
        let quoted = events.first { !$0.title.isEmpty && self.request.localizedStandardContains($0.title) }
        if let quoted { return .named(quoted.title) }
        let named = EventReference.named(request.eventName ?? "")
        if request.event == "named" { return named }
        if case .unmatched = named.resolve(in: events, at: .now) {
            return request.event == "next" ? .next : .current
        }
        return named
    }

    private func upcomingEvents() async throws -> [CalendarEvent] {
        await store.loadCalendarsIfNeeded()
        if store.eventAuthorization == .notDetermined {
            try await store.requestFullAccessToEvents()
        }
        guard store.eventAuthorization.allowsReading else { throw PlannerIntentError.noCalendarAccess }
        return await store.backgroundEvents(in: DateInterval(start: .now, duration: 7 * 86_400))
    }

    func place(_ draft: Draft, _ anchor: Anchor, on event: CalendarEvent) async throws {
        let time = EventReference.time(for: event, boundary: anchor.boundary, offsetMinutes: anchor.offsetMinutes)
        guard !draft.isReminder || time > .now else {
            return pose(String(localized: "TimePassed", table: "Intelligence"))
        }
        try await save(draft, at: time)
    }

    private func ask(_ choice: PendingChoice) {
        let usable = choice.options.filter {
            let time = EventReference.time(
                for: $0, boundary: choice.anchor.boundary, offsetMinutes: choice.anchor.offsetMinutes
            )
            return !choice.draft.isReminder || time > .now
        }
        guard !usable.isEmpty else { return pose(String(localized: "TimePassed", table: "Intelligence")) }
        pending = PendingChoice(draft: choice.draft, anchor: choice.anchor, options: usable)
        pose(String(localized: "WhichEvent", table: "Intelligence") + "\n" + Self.list(usable))
    }

    private static func list(_ options: [CalendarEvent]) -> String {
        options.enumerated().map { index, event in
            let today = Calendar.current.isDateInToday(event.startDate)
            let dates = event.startDate..<event.endDate
            let span = dates.formatted(date: today ? .omitted : .abbreviated, time: .shortened)
            return "\(index + 1). \(event.title) (\(span))"
        }
        .joined(separator: "\n")
    }

    func pose(_ question: String) {
        asked = true
        messages.append(Message(text: question))
    }

    func repeatQuestion(_ choice: PendingChoice) {
        var repeated = choice
        repeated.repeated = true
        pending = repeated
        pose(String(localized: "WhichEvent", table: "Intelligence") + "\n" + Self.list(choice.options))
    }

    func reply(_ answer: String, to choice: PendingChoice) async throws -> ChoiceReply {
        switch EventReference.reply(answer, choosingFrom: choice.options.map(\.title)) {
        case .option(let index): return .event(choice.options[index])
        case .other: return .other
        case .unclear: break
        }
        let selects = String(localized: "Choice.Selects", table: "IntelligencePrompts")
        let other = String(localized: "Choice.Other", table: "IntelligencePrompts")
        let numbers = choice.options.indices.map { "\($0 + 1)" }
        let root = DynamicGenerationSchema(name: "Reply", properties: [
            .init(name: "meaning", schema: DynamicGenerationSchema(name: "Meaning", anyOf: [selects, other])),
            .init(name: "option", schema: DynamicGenerationSchema(name: "Option", anyOf: numbers))
        ])
        let schema = try GenerationSchema(root: root, dependencies: [])
        let session = LanguageModelSession(instructions: String(localized: "Choice", table: "IntelligencePrompts"))
        let prompt = String(
            localized: "Choice.Prompt \(Self.list(choice.options)) \(answer)", table: "IntelligencePrompts"
        )
        let content = try await session.respond(to: prompt, schema: schema).content
        guard try content.value(String.self, forProperty: "meaning") == selects,
              let index = numbers.firstIndex(of: try content.value(String.self, forProperty: "option"))
        else { return .unclear }
        return .event(choice.options[index])
    }
}
