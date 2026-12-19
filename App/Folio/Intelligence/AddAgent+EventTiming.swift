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
    }

    enum ChoiceReply {
        case event(CalendarEvent)
        case ambiguous
        case declined
        case other
    }

    private func choice(
        _ instructions: String.LocalizationValue, for prompt: String, among labels: [String.LocalizationValue]
    ) async throws -> Int? {
        let labels = labels.map { String(localized: $0, table: "IntelligencePrompts") }
        let choices = DynamicGenerationSchema(name: "Choice", anyOf: labels)
        let root = DynamicGenerationSchema(name: "Answer", properties: [.init(name: "choice", schema: choices)])
        let schema = try GenerationSchema(root: root, dependencies: [])
        let rules = String(localized: instructions, table: "IntelligencePrompts")
        let label = try await Self.session(instructions: rules, tools: []).respond(to: prompt, schema: schema).content
            .value(String.self, forProperty: "choice")
        return labels.firstIndex(of: label)
    }

    func countsFromEvent() async throws -> Bool {
        try await choice("Basis", for: request, among: ["Basis.Event", "Basis.Own"]) == 0
    }

    func scheduleAroundEvent(_ request: ScheduleAroundEvent.Arguments) async throws -> String {
        try countStep()
        if request.kind == "alarm" && !answeringAlarm && !mentionsAlarm(self.request) {
            return "Choose an event or reminder unless the user requested an alarm."
        }
        answeringAlarm = answeringAlarm || request.kind == "alarm"
        var draft = Draft(kind: answeringAlarm ? "alarm" : request.kind, title: request.title)
        let anchor = try await anchor(for: request, sizing: &draft)
        let events = try await upcomingEvents()
        var positional: EventReference? = switch request.event {
        case "current": .current
        case "next": .next
        default: nil
        }
        var resolution = positional?.resolve(in: events, at: .now) ?? .missing
        if try await namesEvent(request, positional: positional != nil) {
            resolution = EventReference.named(noun).resolve(in: events, at: .now)
            positional = nil
        }
        switch resolution {
        case .event(let event):
            try await place(draft, anchor, on: event)
        case .choose(let options):
            ask(PendingChoice(draft: draft, anchor: anchor, options: Array(options.prefix(5))))
        case .missing:
            if !noun.isEmpty, positional == nil, fold(noun) == fold(request.title) { throw LookupError.notEventTimed }
            pose(String(localized: positional == .current ? "NoCurrentEvent" : "EventNotFound", table: "Intelligence"))
        }
        throw LookupError.finished
    }

    /// Keeps only amounts the request gives: its digits, or for an offset in words, a separate check.
    private func anchor(for request: ScheduleAroundEvent.Arguments, sizing draft: inout Draft) async throws -> Anchor {
        let folded = fold(self.request)
        if draft.kind == "event", let length = request.durationMinutes, length > 0, folded.contains("\(length)") {
            draft.length = TimeInterval(length) * 60
        }
        var minutes = request.offset == "exact" ? 0 : abs(request.minutes)
        if minutes > 0, draft.length != nil, minutes == request.durationMinutes,
           folded.components(separatedBy: "\(minutes)").count < 3 { minutes = 0 }
        if minutes > 0, !folded.contains("\(minutes)"),
           try await choice("Amount", for: self.request, among: ["Amount.Stated", "Amount.None"]) != 0 { minutes = 0 }
        return Anchor(
            boundary: EventReference.Boundary(rawValue: request.boundary) ?? .end,
            offsetMinutes: request.offset == "earlier" ? -minutes : minutes
        )
    }

    private func namesEvent(_ request: ScheduleAroundEvent.Arguments, positional: Bool) async throws -> Bool {
        noun = try await eventNoun()
        guard positional, !noun.isEmpty else { return !positional }
        return try await choice("Phrase", for: noun, among: ["Phrase.General", "Phrase.Name"]) == 1
    }

    /// The model's word for the event the request counts from, kept only when the request contains it.
    private func eventNoun() async throws -> String {
        let root = DynamicGenerationSchema(name: "Event", properties: [
            .init(name: "noun", schema: DynamicGenerationSchema(type: String.self))
        ])
        let schema = try GenerationSchema(root: root, dependencies: [])
        let instructions = String(localized: "Noun", table: "IntelligencePrompts")
        let noun = try await Self.session(instructions: instructions, tools: [])
            .respond(to: request, schema: schema).content.value(String.self, forProperty: "noun")
        let quote = fold(noun)
        return !quote.isEmpty && fold(request).contains(quote) ? noun : ""
    }

    private func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .widthInsensitive, .diacriticInsensitive], locale: nil)
            .trimmingCharacters(in: .whitespacesAndNewlines)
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
        guard draft.kind == "event" || time > .now else {
            return pose(String(localized: "TimePassed", table: "Intelligence"))
        }
        if draft.kind == "alarm" {
            guard alarms.isSupported else {
                attemptedWrite = true
                return showFailure(LookupError.finished)
            }
            return await ring(at: time, label: draft.title)
        }
        try await save(draft, at: time)
    }

    private func ask(_ choice: PendingChoice) {
        let usable = choice.options.filter {
            let time = EventReference.time(
                for: $0, boundary: choice.anchor.boundary, offsetMinutes: choice.anchor.offsetMinutes
            )
            return choice.draft.kind == "event" || time > .now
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

    func settles(_ input: String, answering choice: PendingChoice?) async throws -> Bool {
        switch try await reply(input, to: choice) {
        case .event(let event):
            guard let choice else { return false }
            try await place(choice.draft, choice.anchor, on: event)
        case .ambiguous:
            guard let choice else { return false }
            ask(choice)
        case .declined: decline()
        case .other: return false
        }
        return true
    }

    func decline() {
        declined = true
        messages.append(Message(text: String(localized: "Cancelled", table: "Intelligence")))
    }

    func reply(_ answer: String, to choice: PendingChoice?) async throws -> ChoiceReply {
        let options = choice?.options ?? []
        switch EventReference.reply(answer, choosingFrom: options.map(\.title)) {
        case .option(let index): return .event(options[index])
        case .other: return options.isEmpty ? .other : .ambiguous
        case .unclear: break
        }
        let selects = String(localized: "Choice.Selects", table: "IntelligencePrompts")
        let other = String(localized: "Choice.Other", table: "IntelligencePrompts")
        let declines = String(localized: "Choice.Declines", table: "IntelligencePrompts")
        let numbers = options.indices.map { "\($0 + 1)" }
        let meanings = options.isEmpty ? [other, declines] : [selects, other, declines]
        var properties = [DynamicGenerationSchema.Property(
            name: "meaning", schema: DynamicGenerationSchema(name: "Meaning", anyOf: meanings)
        )]
        if !options.isEmpty {
            properties.append(.init(name: "option", schema: DynamicGenerationSchema(name: "Option", anyOf: numbers)))
        }
        let schema = try GenerationSchema(root: DynamicGenerationSchema(name: "Reply", properties: properties),
                                          dependencies: [])
        let prompt = options.isEmpty
            ? String(localized: "Answer.Prompt \(answer)", table: "IntelligencePrompts")
            : String(localized: "Choice.Prompt \(Self.list(options)) \(answer)", table: "IntelligencePrompts")
        let instructions = String(localized: options.isEmpty ? "Answer" : "Choice", table: "IntelligencePrompts")
        let content = try await Self.session(instructions: instructions, tools: [])
            .respond(to: prompt, schema: schema).content
        let meaning = try content.value(String.self, forProperty: "meaning")
        if meaning == declines { return .declined }
        if let index = EventReference.matchingStart(in: answer, options: options) {
            return meaning == selects ? .event(options[index]) : .ambiguous
        }
        guard meaning == selects,
              let index = numbers.firstIndex(of: try content.value(String.self, forProperty: "option"))
        else { return !options.isEmpty && answer.contains(where: \.isNumber) ? .ambiguous : .other }
        guard EventReference.digits(in: answer, allow: index) else { return .ambiguous }
        return .event(options[index])
    }
}
