import AppIntents
import Planner

struct AppendToEventNoteIntent: AppIntent {
    static let title = LocalizedStringResource("AppendToEventNoteIntent.Title", table: "AppIntents")
    static let description = IntentDescription(
        LocalizedStringResource("AppendToEventNoteIntent.Description", table: "AppIntents"),
        searchKeywords: [
            LocalizedStringResource("EventNote.Keyword.MeetingNotes", table: "AppIntents"),
            LocalizedStringResource("EventNote.Keyword.Minutes", table: "AppIntents")
        ]
    )
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(
        title: LocalizedStringResource("AppendToEventNoteIntent.Text", table: "AppIntents"),
        description: LocalizedStringResource("AppendToDailyNoteIntent.Text.Description", table: "AppIntents"),
        inputOptions: String.IntentInputOptions(multiline: true)
    )
    var text: String

    @Parameter(
        title: LocalizedStringResource("EventNote.Event", table: "AppIntents"),
        description: LocalizedStringResource("AppendToEventNoteIntent.Event.Description", table: "AppIntents")
    )
    var event: EventEntity

    @Dependency private var library: NotesLibrary

    static var parameterSummary: some ParameterSummary {
        Summary("Add \(\.$text) to the note for \(\.$event)", table: "AppIntents")
    }

    @MainActor
    func perform() async throws -> some ReturnsValue<NoteEntity> & ProvidesDialog {
        let calendarStore = CalendarStore()
        let calendarEvent = try await EventIntentActions(store: calendarStore).event(for: event)
        let note = try await NoteIntentActions(library: library)
            .appendToEventNote(text, for: calendarEvent, calendarStore: calendarStore)
        let dialog = String(localized: "Dialog.EventNoteAppended \(calendarEvent.title)", table: "AppIntents")
        return .result(value: note, dialog: IntentDialog(stringLiteral: dialog))
    }
}
