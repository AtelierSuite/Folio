import AppIntents
import Planner

struct RecapDayIntent: AppIntent {
    static let title = LocalizedStringResource("RecapIntent.Title", table: "AppIntents")
    static let description = IntentDescription(
        LocalizedStringResource("RecapIntent.Description", table: "AppIntents"),
        searchKeywords: [
            LocalizedStringResource("RecapIntent.Keyword.Review", table: "AppIntents")
        ]
    )
    static let supportedModes: IntentModes = .foreground

    @Parameter(
        title: LocalizedStringResource("RecapIntent.Day", table: "AppIntents"),
        description: LocalizedStringResource("RecapIntent.Day.Description", table: "AppIntents")
    )
    var day: DateComponents?

    @Dependency private var requests: AppDestinationRequests

    static var parameterSummary: some ParameterSummary {
        Summary("Recap \(\.$day)", table: "AppIntents")
    }

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        requests.open(.recap(IntentDay.date(from: day)))
        return .result()
    }
}
