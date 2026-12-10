import AppIntents
import Planner

/// Adds a line to a day's daily note, creating the note first if there isn't one yet.
struct AppendToDailyNoteIntent: AppIntent {
    static let title = LocalizedStringResource("AppendToDailyNoteIntent.Title", table: "AppIntents")
    static let description = IntentDescription(
        LocalizedStringResource("AppendToDailyNoteIntent.Description", table: "AppIntents"),
        searchKeywords: [
            LocalizedStringResource("DailyNote.Keyword.Journal", table: "AppIntents"),
            LocalizedStringResource("DailyNote.Keyword.Log", table: "AppIntents")
        ]
    )

    @Parameter(
        title: LocalizedStringResource("AppendToDailyNoteIntent.Text", table: "AppIntents"),
        description: LocalizedStringResource("AppendToDailyNoteIntent.Text.Description", table: "AppIntents"),
        inputOptions: String.IntentInputOptions(multiline: true)
    )
    var text: String

    @Parameter(
        title: LocalizedStringResource("DailyNote.Day", table: "AppIntents"),
        description: LocalizedStringResource("DailyNote.Day.Description", table: "AppIntents")
    )
    var day: DateComponents?

    @Dependency private var library: NotesLibrary

    static var parameterSummary: some ParameterSummary {
        Summary("Add \(\.$text) to the daily note for \(\.$day)", table: "AppIntents")
    }

    @MainActor
    func perform() async throws -> some ReturnsValue<NoteEntity> & ProvidesDialog {
        let date = IntentDay.date(from: day)
        let note = try await NoteIntentActions(library: library).appendToDailyNote(text, on: date)
        let dialog = String(localized: "Dialog.DailyNoteAppended \(IntentDateText.day(date))", table: "AppIntents")
        return .result(value: note, dialog: IntentDialog(stringLiteral: dialog))
    }
}
