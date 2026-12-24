import Planner
import SwiftUI

struct SettingsCategoryView: View {
    let category: SettingsCategory

    var body: some View {
        switch category {
        case .general: GeneralSettingsView()
        case .accounts: AccountsSettingsView()
        case .calendars: CalendarsSettingsView()
        case .reminders: RemindersSettingsView()
        case .workWeek: WorkWeekSettingsView()
        case .flexTime: FlexTimeSettingsView()
        case .locations: LocationSettingsView()
        case .notes: NotesSettingsView()
        case .notifications: NotificationSettingsView()
        case .intelligence: IntelligenceSettingsView()
        case .eventNotifications: CalendarNotificationSettingsView(kind: .event)
        case .reminderNotifications: CalendarNotificationSettingsView(kind: .reminder)
        case .recap: RecapSettingsView()
        case .wakeUpAlarm: WakeUpAlarmSettingsView()
        case .travel: TravelSettingsView()
        case .countdowns: CountdownSettingsView()
        case .energyLevel: EnergyLevelSettingsView()
        case .workouts: WorkoutSettingsView()
        case .sleep: SleepSettingsView()
        case .medications: MedicationSettingsView()
        case .weather: WeatherSettingsView()
        case .birthdays: BirthdaySettingsView()
        case .search: SearchSettingsView()
        case .mcpServer:
            #if os(macOS)
            MCPServerSettingsView()
            #else
            EmptyView()
            #endif
        case .advanced: AdvancedSettingsView()
        case .attributions:
            #if os(macOS)
            AttributionsSettingsView()
            #else
            EmptyView()
            #endif
        #if DEBUG
        case .debug: DebugSettingsView()
        #endif
        }
    }
}
