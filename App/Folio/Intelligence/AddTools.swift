import FoundationModels

@available(iOS 27, macOS 27, *)
nonisolated struct SearchAgenda: Tool {
    let agent: AddAgent
    let name = "searchAgenda"
    let description = "Read one day or search up to 31 days by title. Event numbers identify note targets."

    @Generable
    struct Arguments {
        @Guide(description: "First local day, yyyy-MM-dd")
        var day: String
        var days: Int?
        var titleContains: String?
    }

    func call(arguments: Arguments) async throws -> String {
        try await agent.search(arguments)
    }
}

@available(iOS 27, macOS 27, *)
nonisolated struct ScheduleItem: Tool {
    let agent: AddAgent
    let name = "scheduleItem"
    let description = "Schedule a calendar event by default. Use reminder only for explicit reminder requests."

    @Generable
    struct Arguments {
        @Guide(description: "Default to event, including activities without times.", .anyOf(["event", "reminder"]))
        var kind: String
        var title: String
        @Guide(description: "Local yyyy-MM-dd HH:mm, 24-hour clock")
        var start: String
        @Guide(description: "Optional event end, yyyy-MM-dd HH:mm")
        var end: String?
        var location: String?
    }

    func call(arguments: Arguments) async throws -> String {
        try await agent.schedule(arguments)
    }
}

@available(iOS 27, macOS 27, *)
nonisolated struct AddNote: Tool {
    let agent: AddAgent
    let name = "addNote"
    let description = "Append to an event or daily note, creating it if needed, or create a standalone note."

    @Generable
    struct Arguments {
        @Guide(.anyOf(["event", "daily", "standalone"]))
        var kind: String
        var text: String
        @Guide(description: "For event notes only, the event number from searchAgenda")
        var eventNumber: Int?
        @Guide(description: "For daily notes only, yyyy-MM-dd")
        var day: String?
        var title: String?
    }

    func call(arguments: Arguments) async throws -> String {
        try await agent.addNote(arguments)
    }
}

@available(iOS 27, macOS 27, *)
nonisolated struct ReadNote: Tool {
    let agent: AddAgent
    let name = "readNote"
    let description = "Read a linked note only when asked. Supply either an event number or a daily note date."

    @Generable
    struct Arguments {
        var eventNumber: Int?
        @Guide(description: "Daily note date, yyyy-MM-dd")
        var day: String?
    }

    func call(arguments: Arguments) async throws -> String {
        try await agent.readNote(arguments)
    }
}
