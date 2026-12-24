import Planner
import SwiftUI

enum SettingsCategory: String, CaseIterable, Identifiable {
    case general
    case accounts
    case calendars
    case reminders
    case workWeek
    case flexTime
    case locations
    case notes
    case notifications
    case intelligence
    case eventNotifications
    case reminderNotifications
    case recap
    case wakeUpAlarm
    case travel
    case countdowns
    case energyLevel
    case workouts
    case sleep
    case medications
    case weather
    case birthdays
    case search
    case mcpServer
    case advanced
    case attributions
    #if DEBUG
    case debug
    #endif

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: String(localized: "Category.General", table: "Settings")
        case .accounts: String(localized: "Category.Accounts", table: "Settings")
        case .calendars: String(localized: "Category.Calendars", table: "Settings")
        case .reminders: String(localized: "Settings.Header", table: "Reminders")
        case .workWeek: String(localized: "WorkWeek.Title", table: "Week")
        case .flexTime: String(localized: "Title", table: "FlexTime")
        case .locations: String(localized: "Settings.Header", table: "Locations")
        case .notes: String(localized: "Category.Notes", table: "Settings")
        case .intelligence: String(localized: "Title", table: "Intelligence")
        case .notifications: String(localized: "Group.NotificationsAndAlarms", table: "Settings")
        case .eventNotifications: String(localized: "Section.Events", table: "NotificationSounds")
        case .reminderNotifications: String(localized: "Section.Reminders", table: "NotificationSounds")
        case .recap: String(localized: "Title", table: "Recap")
        case .wakeUpAlarm: String(localized: "Section", table: "WakeUpAlarms")
        case .travel: String(localized: "Category.Travel", table: "Settings")
        case .countdowns: String(localized: "Category.Countdowns", table: "Settings")
        case .energyLevel: String(localized: "Category.FocusLevel", table: "Settings")
        case .workouts: String(localized: "Category.Workouts", table: "Settings")
        case .sleep: String(localized: "Category.Sleep", table: "Settings")
        case .medications: String(localized: "Category.Medications", table: "Settings")
        case .weather: String(localized: "Category.Weather", table: "Settings")
        case .birthdays: String(localized: "Category.Birthdays", table: "Settings")
        case .search: String(localized: "Category.Search", table: "Settings")
        case .mcpServer: String(localized: "Title", table: "MCPServer")
        case .advanced: String(localized: "Category.Advanced", table: "Settings")
        case .attributions: String(localized: "Title", table: "Attributions")
        #if DEBUG
        case .debug: String(localized: "Category.Debug", table: "Settings")
        #endif
        }
    }

    var icon: ImageResource {
        switch self {
        case .general: .settingsGeneral
        case .accounts: .settingsAccounts
        case .calendars: .settingsCalendars
        case .reminders: .settingsReminders
        case .workWeek: .settingsWorkWeek
        case .flexTime: .settingsFlexTime
        case .locations: .settingsLocations
        case .notes: .settingsNotes
        case .notifications: .settingsNotifications
        case .intelligence: .settingsIntelligence
        case .eventNotifications: .settingsEventNotifications
        case .reminderNotifications: .settingsReminderNotifications
        case .recap: .settingsRecap
        case .wakeUpAlarm: .settingsWakeUpAlarm
        case .travel: .settingsTravel
        case .countdowns: .settingsCountdowns
        case .energyLevel: .settingsEnergyLevel
        case .workouts: .settingsWorkouts
        case .sleep: .settingsSleep
        case .medications: .settingsMedications
        case .weather: .settingsWeather
        case .birthdays: .settingsBirthdays
        case .search: .settingsSearch
        case .mcpServer: .settingsMcpServer
        case .advanced: .settingsAdvanced
        case .attributions: .settingsAttributions
        #if DEBUG
        case .debug: .settingsDebug
        #endif
        }
    }

    var accessibilityIdentifier: String {
        switch self {
        case .notifications: "NotificationSettingsLink"
        default: "SettingsCategory.\(rawValue)"
        }
    }

    func isAvailable(with capabilities: PlatformCapabilities) -> Bool {
        switch self {
        case .intelligence: capabilities.supportsIntelligence
        case .wakeUpAlarm: capabilities.supports(.alarms)
        case .countdowns: capabilities.supports(.liveActivityCountdown)
        case .energyLevel, .sleep: capabilities.supports(.sleep)
        case .medications: capabilities.supports(.medications)
        case .workouts: capabilities.supports(.workouts)
        case .mcpServer: capabilities.supports(.mcpServer)
        case .attributions: capabilities.supports(.attributions)
        default: true
        }
    }
}
