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

        var identifier: String {
            switch self {
            case .event: "Intelligence.OpenEvent"
            case .reminder: "Intelligence.OpenReminder"
            case .note: "Intelligence.OpenNote"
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
    var messages: [Message] = []
    var busy = false
    var events: [Int: CalendarEvent] = [:]
    var attemptedWrite = false
    var searches = 0
    let clock: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter
    }()

    init(store: CalendarStore, library: NotesLibrary) {
        self.store = store
        self.library = library
    }

    func send(_ input: String) async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        events.removeAll()
        searches = 0
        attemptedWrite = false
        let history = recentContext
        messages.append(Message(text: input, fromUser: true))
        let now = Date.now
        let localTime = clock.string(from: now)
        let weekday = now.formatted(.dateTime.weekday(.wide))
        let instructions = String(
            localized: "Instructions \(localTime) \(weekday)",
            table: "IntelligencePrompts"
        )
        let tools: [any Tool] = [
            SearchAgenda(agent: self), ScheduleItem(agent: self), ReadNote(agent: self), AddNote(agent: self)
        ]
        let session = Self.session(instructions: instructions, tools: tools)
        do {
            let prompt = try await compact(history, input: input, instructions: instructions, tools: tools)
            try Task.checkCancellation()
            let response = try await session.respond(to: prompt)
            if !attemptedWrite {
                let blocks = MarkdownDocument(parsing: response.content).blocks
                messages.append(Message(text: response.content, reply: blocks.isEmpty ? nil : blocks))
            }
        } catch {
            if !Task.isCancelled && !attemptedWrite { messages.append(Message(text: error.localizedDescription)) }
        }
    }

    private nonisolated static func session(instructions: String, tools: [any Tool]) -> LanguageModelSession {
        let profile = LanguageModelSession.Profile {
            Instructions(instructions)
            tools
        }
        .toolCallingMode(.allowed)
        .maximumResponseTokens(512)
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
