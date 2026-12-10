import AppIntents
import Planner

struct OpenNoteIntent: OpenIntent {
    static let title = LocalizedStringResource("OpenNoteIntent.Title", table: "Spotlight")
    static let description = IntentDescription(
        LocalizedStringResource("OpenNoteIntent.Description", table: "Spotlight")
    )

    @Parameter(
        title: LocalizedStringResource("OpenNoteIntent.Note", table: "Spotlight"),
        description: LocalizedStringResource("OpenNoteIntent.Note.Description", table: "Spotlight")
    )
    var target: NoteEntity

    @Dependency private var navigator: NoteNavigator

    @MainActor
    func perform() async throws -> some IntentResult {
        navigator.openNote(at: target.url)
        return .result()
    }
}
