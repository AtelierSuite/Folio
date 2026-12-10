import AppIntents
import Foundation

/// A day's events and open reminders, returned to Siri and Shortcuts so later steps can use each item.
public struct AgendaEntity: TransientAppEntity, Sendable {
    public static let typeDisplayRepresentation = TypeDisplayRepresentation(
        name: LocalizedStringResource("AgendaEntity.TypeName", table: "AppIntents", bundle: #bundle)
    )

    @Property(title: LocalizedStringResource("AgendaEntity.Day", table: "AppIntents", bundle: #bundle))
    public var day: Date

    @Property(title: LocalizedStringResource("AgendaEntity.Events", table: "AppIntents", bundle: #bundle))
    public var events: [EventEntity]

    @Property(title: LocalizedStringResource("AgendaEntity.Reminders", table: "AppIntents", bundle: #bundle))
    public var reminders: [ReminderEntity]

    public init() {
        day = .now
        events = []
        reminders = []
    }

    public init(day: Date, briefing: AgendaBriefing) {
        self.day = day
        events = briefing.events.map(EventEntity.init)
        reminders = briefing.reminders.map(ReminderEntity.init)
    }

    public var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(IntentDateText.day(day))",
            image: DisplayRepresentation.Image(systemName: "calendar")
        )
    }
}
