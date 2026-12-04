import AppIntents
import Planner

nonisolated struct FocusFilterSummary {
    let filter: FocusFilter
    let calendarTitles: [String]

    var displayRepresentation: DisplayRepresentation {
        guard let subtitle else { return DisplayRepresentation(title: title) }
        return DisplayRepresentation(title: title, subtitle: subtitle)
    }

    private var title: LocalizedStringResource {
        if !filter.showsEvents {
            return LocalizedStringResource("Summary.NoEvents", table: "Focus")
        }
        guard !calendarTitles.isEmpty else {
            return LocalizedStringResource("Summary.AllCalendars", table: "Focus")
        }
        let titles = calendarTitles.formatted(.list(type: .and))
        return LocalizedStringResource("Summary.Calendars \(titles)", table: "Focus")
    }

    private var subtitle: LocalizedStringResource? {
        let hidden = hiddenItems
        guard !hidden.isEmpty else { return nil }
        let names = hidden.map { String(localized: $0) }.formatted(.list(type: .and))
        return LocalizedStringResource("Summary.Hides \(names)", table: "Focus")
    }

    private var hiddenItems: [LocalizedStringResource] {
        var items: [LocalizedStringResource] = []
        if !filter.showsReminders {
            items.append(LocalizedStringResource("Item.Reminders", table: "Focus"))
        }
        if !filter.showsSleep {
            items.append(LocalizedStringResource("Item.Sleep", table: "Focus"))
        }
        if !filter.showsWorkouts {
            items.append(LocalizedStringResource("Item.Workouts", table: "Focus"))
        }
        if !filter.showsMedications {
            items.append(LocalizedStringResource("Item.Medications", table: "Focus"))
        }
        return items
    }
}
