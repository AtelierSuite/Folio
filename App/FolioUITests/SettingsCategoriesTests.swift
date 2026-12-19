import XCTest

final class SettingsCategoriesTests: XCTestCase {
    private static let categoryContents: [(category: String, identifier: String)] = [
        ("general", "EventTapBehaviorPicker"),
        ("accounts", "AccountsForm"),
        ("calendars", "SecondaryTimeZoneToggle"),
        ("workWeek", "WorkWeek.Day.5"),
        ("locations", "DefaultLocationButton"),
        ("notes", "LinkedNotes.WritesLinkToEvent"),
        ("search", "Search.Settings.MonthsBack"),
        ("weather", "WeatherToggle"),
        ("birthdays", "BirthdaysForm"),
        ("wakeUpAlarm", "WakeUpAlarmToggle"),
        ("travel", "LeaveAlertsToggle"),
        ("medications", "MedicationTimelineToggle"),
        ("advanced", "NotificationsScheduledCount")
    ]

    @MainActor
    func testEveryCategoryOpensItsSettings() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-FolioSkipOnboarding", "-AppleLanguages", "(en)"]
        app.launch()

        app.buttons["Settings"].firstMatch.tap()
        XCTAssertTrue(app.buttons["SettingsCategory.general"].waitForExistence(timeout: 10))
        attachScreenshot(named: "SettingsRoot")

        for (category, identifier) in Self.categoryContents {
            app.openSettingsCategory(category)
            let content = app.descendants(matching: .any)[identifier].firstMatch
            for _ in 0..<3 where !content.waitForExistence(timeout: 2) {
                app.swipeUp()
            }
            XCTAssertTrue(content.waitForExistence(timeout: 5), "\(category) is missing \(identifier)")
            attachScreenshot(named: "Settings-\(category)")
            app.navigationBars.buttons.element(boundBy: 0).tap()
        }
    }

    @MainActor
    func testNotificationsAndAlarmsOpensBothAlertTypes() {
        let app = XCUIApplication()
        app.launchArguments += ["-FolioSkipOnboarding", "-AppleLanguages", "(en)"]
        app.launch()
        app.buttons["Settings"].firstMatch.tap()
        let general = app.buttons["SettingsCategory.general"]
        XCTAssertTrue(general.waitForExistence(timeout: 10))
        let notifications = app.buttons["NotificationSettingsLink"]
        XCTAssertGreaterThan(notifications.frame.minY, general.frame.minY)
        XCTAssertFalse(app.buttons["SettingsCategory.eventNotifications"].exists)
        XCTAssertFalse(app.buttons["SettingsCategory.reminderNotifications"].exists)
        app.openSettingsCategory("notifications")
        for category in ["eventNotifications", "reminderNotifications"] {
            app.buttons["SettingsCategory.\(category)"].tap()
            let kind = category == "eventNotifications" ? "Events" : "Reminders"
            let sound = app.descendants(matching: .any)["NotificationSoundDefault.\(kind)"].firstMatch
            XCTAssertTrue(sound.waitForExistence(timeout: 5))
            attachScreenshot(named: "Settings-\(category)")
            app.navigationBars.buttons.element(boundBy: 0).tap()
        }
        XCTAssertTrue(app.buttons["AlarmSnoozeTimePicker"].exists)
        XCTAssertTrue(app.switches["NotificationsEnabledToggle"].waitForExistence(timeout: 5))
        attachScreenshot(named: "Settings-notifications")
    }

    @MainActor
    func testSourceCodeLinkIsShown() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-FolioSkipOnboarding", "-AppleLanguages", "(en)"]
        app.launch()

        app.buttons["Settings"].firstMatch.tap()
        XCTAssertTrue(app.buttons["SettingsCategory.general"].waitForExistence(timeout: 10))
        let link = app.links["SourceCodeLink"]
        for _ in 0..<6 where !link.exists {
            app.swipeUp()
        }
        XCTAssertTrue(link.waitForExistence(timeout: 5))
        XCTAssertTrue(link.label.contains("AtelierSuite/Folio"))
        attachScreenshot(named: "Settings-SourceCode")
    }

    @MainActor
    private func attachScreenshot(named name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
