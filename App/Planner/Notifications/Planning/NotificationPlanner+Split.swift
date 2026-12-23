import Foundation

extension NotificationPlanner {
    public static let alarmLimit = 32

    public func plan(
        events: [CalendarEvent],
        reminders: [ReminderItem],
        after now: Date,
        budget: Int,
        alarmBudget: Int?,
        eventImages: [CalendarItemReference: URL] = [:],
        interactiveAlerts: [String: Date] = [:]
    ) -> NotificationPlan {
        let everything = plan(events: events, reminders: reminders, after: now, budget: .max, eventImages: eventImages)
            .map { alarmBudget != nil || $0.style != .alarm ? $0 : $0.restyled(.timeSensitive) }
            .sorted { ($0.fireDate, $0.id) < ($1.fireDate, $1.id) }
        let interactive = everything.filter {
            $0.style == .interactive && interactiveAlerts[$0.reference.localIdentifier] == $0.fireDate
        }
        let interactiveIdentifiers = Set(interactive.map(\.id))
        let allAlarms = everything.filter { $0.style == .alarm }
        let alarms = Array(allAlarms.prefix(max(0, alarmBudget ?? 0)))
        let overflow = allAlarms.dropFirst(alarms.count).map { $0.restyled(.timeSensitive) }
        let ordinary = everything.filter { $0.style != .alarm && !interactiveIdentifiers.contains($0.id) }
        let notifications = (ordinary + overflow)
            .sorted { ($0.fireDate, $0.id) < ($1.fireDate, $1.id) }
        return NotificationPlan(
            notifications: Array(notifications.prefix(max(0, budget))),
            alarms: alarms,
            interactive: interactive,
            liveAlarmSources: alarmBudget == nil ? [] : liveAlarmSources(events: events, reminders: reminders, at: now)
        )
    }

    /// Alarms that have rung may still be snoozing, so this looks back far enough to keep theirs live too.
    func liveAlarmSources(events: [CalendarEvent], reminders: [ReminderItem], at now: Date) -> Set<String> {
        let recent = plan(
            events: events,
            reminders: reminders,
            after: now.addingTimeInterval(-AlarmSynchronizer.heldAlarmLookBack),
            budget: .max
        )
        return Set(recent.filter { $0.style == .alarm }.map(\.alarmSource))
    }
}
