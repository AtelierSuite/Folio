import AppIntents
import Planner

struct GetEventNoteIntent: AppIntent {
    static let title = LocalizedStringResource("GetEventNoteIntent.Title", table: "AppIntents")
    static let description = IntentDescription(
        LocalizedStringResource("GetEventNoteIntent.Description", table: "AppIntents"),
        searchKeywords: [
            LocalizedStringResource("EventNote.Keyword.MeetingNotes", table: "AppIntents"),
            LocalizedStringResource("EventNote.Keyword.Minutes", table: "AppIntents")
        ]
    )
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(
        title: LocalizedStringResource("EventNote.Event", table: "AppIntents"),
        description: LocalizedStringResource("EventNote.Event.Description", table: "AppIntents")
    )
    var event: EventEntity

    @Dependency private var library: NotesLibrary

    static var parameterSummary: some ParameterSummary {
        Summary("Get the note for \(\.$event)", table: "AppIntents")
    }

    init() {}

    init(event: EventEntity) {
        self.event = event
    }

    @MainActor
    func perform() async throws -> some ReturnsValue<NoteEntity> {
        let calendarStore = CalendarStore()
        let calendarEvent = try await EventIntentActions(store: calendarStore).event(for: event)
        let actions = NoteIntentActions(library: library)
        return .result(value: try await actions.eventNote(for: calendarEvent, calendarStore: calendarStore))
    }
}
