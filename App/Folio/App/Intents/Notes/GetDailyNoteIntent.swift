import AppIntents
import Planner

struct GetDailyNoteIntent: AppIntent {
    static let title = LocalizedStringResource("GetDailyNoteIntent.Title", table: "AppIntents")
    static let description = IntentDescription(
        LocalizedStringResource("GetDailyNoteIntent.Description", table: "AppIntents"),
        searchKeywords: [
            LocalizedStringResource("DailyNote.Keyword.Journal", table: "AppIntents"),
            LocalizedStringResource("DailyNote.Keyword.Log", table: "AppIntents")
        ]
    )
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(
        title: LocalizedStringResource("DailyNote.Day", table: "AppIntents"),
        description: LocalizedStringResource("DailyNote.Day.Description", table: "AppIntents")
    )
    var day: Date?

    @Dependency private var library: NotesLibrary

    static var parameterSummary: some ParameterSummary {
        Summary("Get the daily note for \(\.$day)", table: "AppIntents")
    }

    @MainActor
    func perform() async throws -> some ReturnsValue<NoteEntity> {
        .result(value: try await NoteIntentActions(library: library).dailyNote(on: day ?? .now))
    }
}
