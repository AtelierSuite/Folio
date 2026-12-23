import Foundation
import Testing
@testable import Planner

struct NotificationSoundSettingsTests {
    @Test func listSoundOverridesTheReminderSound() throws {
        let defaults = try #require(UserDefaults(suiteName: "NotificationSoundSettingsTests.\(UUID().uuidString)"))
        let settings = NotificationSoundSettings(defaults: defaults)
        #expect(settings.resolvedSound(for: .reminder, calendarIdentifier: "list") == .system)
        settings.setSound(.suzu, for: .reminder)
        settings.setSound(.silent, forCalendar: "list")
        #expect(settings.resolvedSound(for: .reminder, calendarIdentifier: "list") == .silent)
        #expect(settings.resolvedSound(for: .reminder, calendarIdentifier: "other") == .suzu)
        #expect(settings.resolvedSound(for: .reminder, calendarIdentifier: nil) == .suzu)
    }
}
