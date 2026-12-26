import Planner
import SwiftUI

@MainActor
struct EventPlatformMenu {
    let event: CalendarEvent
    let actions: EventActions

    var menu: PlatformMenu {
        PlatformMenu(sections: actions.sections(for: event).map { $0.map(entry(for:)) })
    }

    private func entry(for item: EventMenuItem) -> PlatformMenu.Entry {
        let children: [PlatformMenu.ChildSection] = if case .moveToCalendar(let calendars) = item {
            CalendarAccountGroup.groups(from: calendars).map { group in
                PlatformMenu.ChildSection(title: group.title, entries: group.calendars.map { calendar in
                    PlatformMenu.Entry(
                        title: calendar.title, icon: .system("circle.fill", color: calendar.color),
                        identifier: "EventMenu.MoveTo.\(calendar.id)"
                    ) { [actions, event] in actions.move(event, to: calendar) }
                })
            }
        } else {
            []
        }
        return PlatformMenu.Entry(
            title: item.title, icon: item.icon, isDestructive: item.isDestructive,
            identifier: item.accessibilityIdentifier, children: children
        ) { [actions, event] in actions.perform(item, on: event) }
    }
}
