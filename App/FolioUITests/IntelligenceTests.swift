import XCTest

final class IntelligenceTests: XCTestCase {
    @MainActor
    func testComposerAndDismissal() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-FolioSkipOnboarding", "-FolioTestIntelligenceUI", "-Intelligence.Add", "YES"]
        app.launch()
        let add = app.buttons["Intelligence.Add"]
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        add.tap()
        let send = app.buttons["Intelligence.Send"]
        XCTAssertTrue(send.waitForExistence(timeout: 5))
        XCTAssertFalse(send.isEnabled)
        app.typeText("Tomorrow 12pm lunch with friends")
        XCTAssertTrue(send.isEnabled)
        app.buttons["Intelligence.Close"].tap()
        XCTAssertTrue(add.waitForExistence(timeout: 5))
        XCTAssertFalse(send.exists)
    }
}
