import AppIntents
import Planner
import WidgetKit

struct FolioFocusFilter: SetFocusFilterIntent {
    static let title = LocalizedStringResource("Filter.Title", table: "Focus")
    static let description = IntentDescription(LocalizedStringResource("Filter.Description", table: "Focus"))

    @Parameter(title: LocalizedStringResource("Parameter.Calendars", table: "Focus"))
    var calendars: [CalendarEntity]?

    @Parameter(title: LocalizedStringResource("Parameter.ReminderLists", table: "Focus"))
    var reminderLists: [ReminderListEntity]?

    @Parameter(title: LocalizedStringResource("Parameter.ShowsEvents", table: "Focus"), default: true)
    var showsEvents: Bool

    @Parameter(title: LocalizedStringResource("Parameter.ShowsReminders", table: "Focus"), default: true)
    var showsReminders: Bool

    @Parameter(title: LocalizedStringResource("Parameter.ShowsSleep", table: "Focus"), default: true)
    var showsSleep: Bool

    @Parameter(title: LocalizedStringResource("Parameter.ShowsWorkouts", table: "Focus"), default: true)
    var showsWorkouts: Bool

    @Parameter(title: LocalizedStringResource("Parameter.ShowsMedications", table: "Focus"), default: true)
    var showsMedications: Bool

    var displayRepresentation: DisplayRepresentation {
        FocusFilterSummary(filter: filter, calendarTitles: calendars?.map(\.title) ?? []).displayRepresentation
    }

    var filter: FocusFilter {
        FocusFilter(
            calendarIdentifiers: calendars.map { Set($0.map(\.id)) },
            reminderListIdentifiers: reminderLists.map { Set($0.map(\.id)) },
            showsEvents: showsEvents,
            showsReminders: showsReminders,
            showsSleep: showsSleep,
            showsWorkouts: showsWorkouts,
            showsMedications: showsMedications
        )
    }

    func perform() async throws -> some IntentResult {
        FocusFilterStorage().activeFilter = filter
        await MainActor.run {
            NotificationCenter.default.post(name: FocusFilterStorage.didChangeNotification, object: nil)
        }
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}
