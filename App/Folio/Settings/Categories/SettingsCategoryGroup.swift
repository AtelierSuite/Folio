import Foundation
import Planner

struct SettingsCategoryGroup: Hashable {
    let header: String?
    let categories: [SettingsCategory]

    func availableCategories(with capabilities: PlatformCapabilities) -> [SettingsCategory] {
        categories.filter { $0.isAvailable(with: capabilities) }
    }

    static var groups: [SettingsCategoryGroup] {
        var groups = [
            SettingsCategoryGroup(header: nil, categories: [.accounts, .general]),
            SettingsCategoryGroup(header: nil, categories: [.calendars, .reminders, .locations, .notes]),
            SettingsCategoryGroup(
                header: String(localized: "Group.StartingTheDay", table: "Settings"),
                categories: [.wakeUpAlarm, .weather, .birthdays, .flexTime]
            ),
            SettingsCategoryGroup(
                header: String(localized: "Group.DuringTheDay", table: "Settings"),
                categories: [.workWeek, .travel, .countdowns, .energyLevel, .workouts, .medications]
            ),
            SettingsCategoryGroup(
                header: String(localized: "Group.EndingTheDay", table: "Settings"),
                categories: [.sleep, .recap]
            ),
            SettingsCategoryGroup(
                header: String(localized: "Group.NotificationsAndAlarms", table: "Settings"),
                categories: [.notifications, .eventNotifications, .reminderNotifications, .alarms]
            ),
            SettingsCategoryGroup(
                header: String(localized: "Group.System", table: "Settings"),
                categories: [.search, .advanced]
            )
        ]
        #if DEBUG
        if !ScreenshotStage.isActive {
            groups.append(SettingsCategoryGroup(
                header: String(localized: "Group.Developer", table: "Settings"),
                categories: [.debug]
            ))
        }
        #endif
        return groups
    }
}
