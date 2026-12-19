import XCTest

extension XCUIApplication {
    @MainActor
    func openSettingsCategory(_ category: String) {
        if category == "eventNotifications" || category == "reminderNotifications" {
            openSettingsCategory("notifications")
        }
        let identifier = category == "notifications" ? "NotificationSettingsLink" : "SettingsCategory.\(category)"
        let link = buttons[identifier]
        if !link.waitForExistence(timeout: 3) {
            for _ in 0..<4 where !link.exists {
                swipeUp()
            }
            for _ in 0..<8 where !link.exists {
                swipeDown()
            }
        }
        XCTAssertTrue(link.waitForExistence(timeout: 10))
        if !link.isHittable {
            if link.frame.midY < frame.midY {
                swipeDown()
            } else {
                swipeUp()
            }
        }
        link.tap()
    }

    @MainActor
    func openFirstCalendarNotificationSettings() {
        let predicate = NSPredicate(format: "identifier BEGINSWITH %@", "CalendarNotificationRow.")
        let row = buttons.matching(predicate).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
    }
}
