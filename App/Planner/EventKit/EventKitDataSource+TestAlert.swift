#if DEBUG && !os(watchOS)
import EventKit

extension EventKitDataSource {
    public static let testAlertLaunchArgument = "-SeedTestAlertEvent"
    public static let testAlertTitle = "Folio Test Alert"
    public static let currentEventsDefaultsKey = "SeedCurrentTestEvents"

    public func seedTestAlertEvent(
        title: String = testAlertTitle,
        location: String? = "Room 4",
        url: URL? = nil,
        startingIn startDelay: TimeInterval = 120,
        alertBefore: TimeInterval = 60
    ) throws {
        guard authorizationStatus(for: .event).allowsReading,
              let calendar = eventStore.defaultCalendarForNewEvents else { return }
        let now = Date.now
        let window = eventStore.predicateForEvents(
            withStart: now.addingTimeInterval(-86_400), end: now.addingTimeInterval(86_400), calendars: nil
        )
        for existing in eventStore.events(matching: window) where existing.title == title {
            try eventStore.remove(existing, span: .thisEvent, commit: false)
        }
        let event = EKEvent(eventStore: eventStore)
        event.calendar = calendar
        event.title = title
        event.location = location
        event.url = url
        event.startDate = now.addingTimeInterval(startDelay)
        event.endDate = event.startDate.addingTimeInterval(1800)
        event.addAlarm(EKAlarm(relativeOffset: -alertBefore))
        try eventStore.save(event, span: .thisEvent, commit: true)
    }

    public func seedCurrentTestEventsIfRequested() async throws {
        guard let value = UserDefaults.standard.string(forKey: Self.currentEventsDefaultsKey),
              let count = Int(value), authorizationStatus(for: .event).allowsReading else { return }
        let now = Date.now
        let titles = ["Design Review", "Team Sync"]
        let window = eventStore.predicateForEvents(
            withStart: now.addingTimeInterval(-86_400), end: now.addingTimeInterval(86_400), calendars: nil
        )
        for existing in eventStore.events(matching: window)
        where titles.contains(existing.title) || (existing.startDate <= now && now < existing.endDate) {
            try eventStore.remove(existing, span: .thisEvent, commit: false)
        }
        try eventStore.commit()
        let dueSoon = DateInterval(start: now.addingTimeInterval(-86_400), duration: 2 * 86_400)
        for reminder in await incompleteReminders() where reminder.dueDate.map(dueSoon.contains) == true {
            try? await deleteReminder(identifier: reminder.reference.localIdentifier)
        }
        let sinceFiveMinuteMark = now.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 300)
        for (index, title) in titles.prefix(max(1, count)).enumerated() {
            let delay = count == 0 ? 7200 : TimeInterval(index * 300 - 600)
            try seedTestAlertEvent(title: title, location: nil, startingIn: delay - sinceFiveMinuteMark)
        }
    }
}
#endif
