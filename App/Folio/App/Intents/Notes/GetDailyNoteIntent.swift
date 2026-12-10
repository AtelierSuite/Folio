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
    var day: DateComponents?

    @Dependency private var library: NotesLibrary

    static var parameterSummary: some ParameterSummary {
        Summary("Get the daily note for \(\.$day)", table: "AppIntents")
    }

    @MainActor
    func perform() async throws -> some ReturnsValue<NoteEntity?> & ProvidesDialog {
        let date = IntentDay.date(from: day)
        let dayText = IntentDateText.day(date)
        guard let note = try await NoteIntentActions(library: library).existingDailyNote(on: date) else {
            let dialog = String(localized: "Dialog.NoDailyNote \(dayText)", table: "AppIntents")
            return .result(value: nil, dialog: IntentDialog(stringLiteral: dialog))
        }
        let dialog = String(localized: "Dialog.DailyNoteFound \(dayText)", table: "AppIntents")
        return .result(value: note, dialog: IntentDialog(stringLiteral: dialog))
    }
}
