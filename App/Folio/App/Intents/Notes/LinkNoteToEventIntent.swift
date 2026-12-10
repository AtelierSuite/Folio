import AppIntents
import Planner

struct LinkNoteToEventIntent: AppIntent {
    static let title = LocalizedStringResource("LinkNoteToEventIntent.Title", table: "AppIntents")
    static let description = IntentDescription(
        LocalizedStringResource("LinkNoteToEventIntent.Description", table: "AppIntents")
    )
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(
        title: LocalizedStringResource("LinkNoteToEventIntent.Note", table: "AppIntents"),
        description: LocalizedStringResource("LinkNoteToEventIntent.Note.Description", table: "AppIntents")
    )
    var note: NoteEntity

    @Parameter(
        title: LocalizedStringResource("EventNote.Event", table: "AppIntents"),
        description: LocalizedStringResource("LinkNoteToEventIntent.Event.Description", table: "AppIntents")
    )
    var event: EventEntity

    @Dependency private var library: NotesLibrary

    static var parameterSummary: some ParameterSummary {
        Summary("Link \(\.$note) to \(\.$event)", table: "AppIntents")
    }

    @MainActor
    func perform() async throws -> some ReturnsValue<NoteEntity> & ProvidesDialog {
        let calendarStore = CalendarStore()
        let calendarEvent = try await EventIntentActions(store: calendarStore).event(for: event)
        try await NoteIntentActions(library: library).link(note, to: calendarEvent, calendarStore: calendarStore)
        let dialog = String(localized: "Dialog.NoteLinked \(note.title) \(calendarEvent.title)", table: "AppIntents")
        return .result(value: note, dialog: IntentDialog(stringLiteral: dialog))
    }
}
