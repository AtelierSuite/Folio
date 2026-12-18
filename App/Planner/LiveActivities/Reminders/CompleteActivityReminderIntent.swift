#if os(iOS)
import AppIntents
import Foundation

public struct CompleteActivityReminderIntent: LiveActivityIntent {
    public static let title = LocalizedStringResource("ToggleReminderIntent.Title", table: "Intents", bundle: #bundle)
    public static let isDiscoverable = false

    @Parameter(title: LocalizedStringResource("ToggleReminderIntent.Reminder", table: "Intents", bundle: #bundle))
    public var reminderIdentifier: String

    public init() {}

    public init(identifier: String) {
        reminderIdentifier = identifier
    }

    public func perform() async throws -> some IntentResult {
        try await ReminderCompletionToggle().setCompleted(true, reminderIdentifier: reminderIdentifier)
        return .result()
    }
}
#endif
