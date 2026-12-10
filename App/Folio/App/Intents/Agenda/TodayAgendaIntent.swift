import AppIntents
import Planner
import SwiftUI

/// Keeps its original type name, which identifies the action in people's saved shortcuts.
struct TodayAgendaIntent: AppIntent {
    static let title = LocalizedStringResource("AgendaIntent.Title", table: "AppIntents")
    static let description = IntentDescription(
        LocalizedStringResource("AgendaIntent.Description", table: "AppIntents"),
        searchKeywords: [
            LocalizedStringResource("AgendaIntent.Keyword.Schedule", table: "AppIntents"),
            LocalizedStringResource("AgendaIntent.Keyword.Plan", table: "AppIntents")
        ]
    )

    @Parameter(
        title: LocalizedStringResource("AgendaIntent.Day", table: "AppIntents"),
        description: LocalizedStringResource("AgendaIntent.Day.Description", table: "AppIntents")
    )
    var day: DateComponents?

    static var parameterSummary: some ParameterSummary {
        Summary("Get the agenda for \(\.$day)", table: "AppIntents")
    }

    init() {}

    func perform() async throws -> some ReturnsValue<AgendaEntity> & ProvidesDialog & ShowsSnippetView {
        guard EventKitDataSource.shared.authorizationStatus(for: .event).allowsReading else {
            throw PlannerIntentError.noCalendarAccess
        }
        let date = IntentDay.date(from: day)
        let briefing = await AgendaBriefingLoader().day(date)
        return .result(
            value: AgendaEntity(day: date, briefing: briefing),
            dialog: IntentDialog(stringLiteral: briefing.dialog),
            view: AgendaSnippetView(briefing: briefing)
        )
    }
}
