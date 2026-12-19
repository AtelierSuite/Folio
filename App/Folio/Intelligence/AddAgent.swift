import FoundationModels
import Planner
import SwiftUI

@available(iOS 27, macOS 27, *)
@Observable
final class AddAgent {
    enum Destination {
        case event(CalendarItemRequest)
        case reminder(CalendarItemRequest)
        case note(NoteEntity)
        case alarm(StandaloneAlarm)

        var identifier: String {
            switch self {
            case .event: "Intelligence.OpenEvent"
            case .reminder: "Intelligence.OpenReminder"
            case .note: "Intelligence.OpenNote"
            case .alarm: "Intelligence.OpenAlarm"
            }
        }
    }

    struct Message: Identifiable {
        let id = UUID()
        let text: String
        var fromUser = false
        var symbol: String?
        var detail: String?
        var destination: Destination?
        var reply: [MarkdownBlock]?
    }

    let store: CalendarStore
    let library: NotesLibrary
    let alarms: StandaloneAlarmCenter
    var messages: [Message] = []
    var busy = false
    var events: [Int: CalendarEvent] = [:]
    var attemptedWrite = false
    var asked = false
    var answering = false
    var saving = false
    var timedByClock = false
    var request = ""
    var searches = 0
    var steps = 0
    var pending: PendingChoice?
    var settled: Bool { attemptedWrite || asked }
    let clock: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter
    }()

    init(store: CalendarStore, library: NotesLibrary, alarms: StandaloneAlarmCenter) {
        #if DEBUG && targetEnvironment(simulator)
        self.store = SchedulingTestSource().map { CalendarStore(source: $0) } ?? store
        #else
        self.store = store
        #endif
        self.library = library
        self.alarms = alarms
    }

    enum RequestKind: CaseIterable {
        case searchSchedule
        case reformatPreviousReply
        case readNote
        case addNote
        case createEventOrReminder
        case other

        var label: String {
            switch self {
            case .searchSchedule: String(localized: "Intent.Agenda", table: "IntelligencePrompts")
            case .reformatPreviousReply: String(localized: "Intent.Format", table: "IntelligencePrompts")
            case .readNote: String(localized: "Intent.ReadNote", table: "IntelligencePrompts")
            case .addNote: String(localized: "Intent.WriteNote", table: "IntelligencePrompts")
            case .createEventOrReminder: String(localized: "Intent.Schedule", table: "IntelligencePrompts")
            case .other: String(localized: "Intent.Other", table: "IntelligencePrompts")
            }
        }
    }

    private func explicitReadRequest(_ input: String, hasReply: Bool) -> RequestKind? {
        let text = input.lowercased()
        let table = text.contains(/表にして|表にまとめ|表形式に|整理成表格|改成表格|转成表格|轉成表格|표로/)
            || text.contains(/\b(as a table|into a table|en tableau|als tabelle|in tabella|als tabel|thành bảng)\b/)
        let dated = text.contains(/明日|今日|昨日|明天|今天|昨天|本周|下周|今週|来週|내일|오늘/)
            || text.contains(/\b(today|tomorrow)(['’]s)?\b/)
            || text.contains(/\b(demain|heute|morgen|oggi|domani|vandaag|mai)\b/)
        let listing = text.contains(/予定.*(教えて|一覧|リスト|見せて)|列出|有哪些安排|有什么安排|有什麼安排|일정.*보여/)
            || text.contains(/\b(list|show|affiche|zeige|mostra|toon|liệt kê)\b/)
        if hasReply, table, !dated { return .reformatPreviousReply }
        let query = text.contains(/^\s*(please |(can|could|would) you (please )?)?(list|show|what['’]s|what|when)\b/)
        let schedule = text.contains(/\b(events?|calendar|schedule|agenda|plans?|reminders?|appointments?)\b/)
        if (listing && dated) || (query && (schedule || dated)) { return .searchSchedule }
        return nil
    }

    private func classify(_ input: String, history: [String]) async throws -> RequestKind {
        if let kind = explicitReadRequest(input, hasReply: !history.isEmpty) { return kind }
        let intent = String(localized: "Intent", table: "IntelligencePrompts")
        let classifier = LanguageModelSession(instructions: intent)
        let choices = RequestKind.allCases.filter { (!history.isEmpty && !answering) || $0 != .reformatPreviousReply }
        let kind = DynamicGenerationSchema(name: "Action", anyOf: choices.map(\.label))
        let root = DynamicGenerationSchema(name: "Intent", properties: [.init(name: "action", schema: kind)])
        let schema = try GenerationSchema(root: root, dependencies: [])
        let request = try await compact(Array(history.suffix(2)), input: input, instructions: intent, tools: [])
        let response = try await classifier.respond(to: request, schema: schema)
        let label = try response.content.value(String.self, forProperty: "action")
        return choices.first { $0.label == label } ?? .other
    }

    private func mentionsAlarm(_ input: String) -> Bool {
        let text = input.lowercased()
        return text.contains(/alarm|wake|アラーム|目覚まし|起こして|闹钟|鬧鐘|叫我起|叫醒|알람|깨워/)
            || text.contains(/réveil|wecker|weck mich|sveglia|wekker|wek me|báo thức|đánh thức/)
    }

    private func tools(for kind: RequestKind, input: String) -> [any Tool] {
        switch kind {
        case .searchSchedule: [SearchAgenda(agent: self)]
        case .readNote: [SearchAgenda(agent: self), ReadNote(agent: self)]
        case .addNote: [SearchAgenda(agent: self), AddNote(agent: self)]
        case .createEventOrReminder:
            timedByClock
                ? [ScheduleItem(agent: self)]
                    + (alarms.isSupported && mentionsAlarm(input) ? [SetAlarm(agent: self)] : [])
                : [ScheduleAroundEvent(agent: self)]
        case .other, .reformatPreviousReply: []
        }
    }

    func send(_ input: String) async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        events.removeAll()
        searches = 0
        attemptedWrite = false
        answering = asked
        asked = false
        saving = false
        steps = 0
        request = input
        timedByClock = answering
        let history = recentContext
        messages.append(Message(text: input, fromUser: true))
        let now = Date.now
        let localTime = clock.string(from: now)
        let weekday = now.formatted(.dateTime.weekday(.wide))
        var instructions = String(
            localized: "Instructions \(localTime) \(weekday)",
            table: "IntelligencePrompts"
        )
        if let day = WeekdayMention.resolve(in: input, now: now, calendar: clock.calendar, locale: .current) {
            instructions += "\n\(day.name) = \(clock.string(from: day.date).prefix(10))"
        }
        var reply: String?
        var failure: Error?
        let choice = pending
        pending = nil
        do {
            if let choice {
                switch try await self.reply(input, to: choice) {
                case .event(let event): return try await place(choice.draft, choice.anchor, on: event)
                case .unclear where !choice.repeated: return repeatQuestion(choice)
                case .unclear, .other: break
                }
            }
            reply = try await respond(to: input, history: history, instructions: instructions)
        } catch {
            failure = error
        }
        guard !Task.isCancelled, !settled else { return }
        if let failure {
            showFailure(failure)
        } else if let reply, !saving {
            let blocks = MarkdownDocument(parsing: reply).blocks
            messages.append(Message(text: reply, reply: blocks.isEmpty ? nil : blocks))
        } else {
            messages.append(Message(text: String(localized: "RequestFailed", table: "Intelligence")))
        }
    }

    private func respond(to input: String, history: [String], instructions: String) async throws -> String {
        let kind = try await classify(input, history: history)
        if kind == .createEventOrReminder, !timedByClock {
            timedByClock = try await !countsFromEvent()
        }
        return try await respond(to: input, as: kind, history: history, instructions: instructions)
    }

    private func respond(
        to input: String, as kind: RequestKind, history: [String], instructions: String
    ) async throws -> String {
        try Task.checkCancellation()
        let tools = tools(for: kind, input: input)
        let formatting = kind == .reformatPreviousReply
        saving = kind == .createEventOrReminder
        var rules = formatting ? String(localized: "Reformat", table: "IntelligencePrompts") : instructions
        if saving {
            let key: String.LocalizationValue = answering ? "Instructions.Answering" : "Instructions.Saving"
            rules += "\n" + String(localized: key, table: "IntelligencePrompts")
        }
        let session = Self.session(instructions: rules, tools: tools, mustCallTools: saving)
        let prompt = try await compact(
            formatting ? Array(history.suffix(1)) : history, input: input, instructions: rules, tools: tools
        )
        try Task.checkCancellation()
        var reply = try await session.respond(to: prompt).content
        let retry = saving ? String(localized: "Instructions.NothingSaved", table: "IntelligencePrompts") : prompt
        for _ in 0..<2 where !settled && (saving || (kind == .searchSchedule && searches == 0)) {
            try Task.checkCancellation()
            reply = try await session.respond(to: retry).content
        }
        return reply
    }

    private nonisolated static func session(
        instructions: String, tools: [any Tool], mustCallTools: Bool = false
    ) -> LanguageModelSession {
        let profile = LanguageModelSession.Profile {
            Instructions(instructions)
            tools
        }
        .toolCallingMode(tools.isEmpty ? .disallowed : mustCallTools ? .required : .allowed)
        .maximumResponseTokens(512)
        .samplingMode(.greedy)
        .historyTransform { entries in
            let calls = entries.indices.filter { if case .toolCalls = entries[$0] { true } else { false } }
            guard calls.count > 2, let first = calls.first else { return entries }
            return Array(entries[..<first]) + entries[calls[calls.count - 2]...]
        }
        return LanguageModelSession(profile: profile)
    }

    private var recentContext: [String] {
        let recent = messages.suffix(20)
        let latestReply = recent.last { !$0.fromUser }?.id
        let userRole = String(localized: "Role.User", table: "IntelligencePrompts")
        let assistantRole = String(localized: "Role.Assistant", table: "IntelligencePrompts")
        return recent.map { message in
            let role = message.fromUser ? userRole : assistantRole
            let text = String(message.id == latestReply ? message.text[...] : message.text.prefix(300))
            let detail = message.detail.map { String($0.prefix(160)) } ?? ""
            let content = detail.isEmpty ? text : "\(text) \(detail)"
            return String(localized: "Context.Message \(role) \(content)", table: "IntelligencePrompts")
        }
    }

    private func compact(
        _ history: [String], input: String, instructions: String, tools: [any Tool]
    ) async throws -> String {
        guard !history.isEmpty else { return input }
        let model = SystemLanguageModel.default
        let overhead = try await model.tokenCount(for: tools) + model.tokenCount(for: Instructions(instructions))
        let budget = model.contextSize - overhead - 1_536
        var lines = history[...]
        while !lines.isEmpty {
            let context = lines.joined(separator: "\n")
            let prompt = String(localized: "Context.Wrapper \(context) \(input)", table: "IntelligencePrompts")
            if try await model.tokenCount(for: Prompt(prompt)) <= budget { return prompt }
            lines = lines.dropFirst(max(1, lines.count / 2))
        }
        return input
    }
}
