#if os(iOS)
import AppIntents
import Foundation

public struct SnoozeActivityReminderIntent: LiveActivityIntent {
    public static let title = LocalizedStringResource(
        "Button.Snooze", table: "Alarms", bundle: #bundle
    )
    public static let isDiscoverable = false

    @Parameter(title: LocalizedStringResource("ToggleReminderIntent.Reminder", table: "Intents", bundle: #bundle))
    public var reminderIdentifier: String

    @Parameter(title: LocalizedStringResource("ReminderEntity.DueDate", table: "AppIntents", bundle: #bundle))
    public var due: Date

    @Parameter(title: LocalizedStringResource("Button.Snooze", table: "Alarms", bundle: #bundle))
    public var minutes: Int

    public init() {}

    public init(entry: ReminderActivityPlan.Entry, minutes: Int) {
        reminderIdentifier = entry.id
        due = entry.due
        self.minutes = minutes
    }

    public func perform() async throws -> some IntentResult {
        let snoozedDue = try await ReminderSnoozer().snooze(
            reminderIdentifier: reminderIdentifier, due: due, minutes: minutes
        )
        if let snoozedDue {
            await ReminderActivityAttributes.removeSnoozed(reminderIdentifier, due: snoozedDue)
        } else {
            await ReminderActivityAttributes.removeCompleted(reminderIdentifier)
        }
        return .result()
    }
}
#endif
