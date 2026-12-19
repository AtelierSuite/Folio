import XCTest

final class IntelligenceTests: XCTestCase {
    @MainActor
    func testComposerAndDismissal() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-FolioSkipOnboarding", "-FolioTestIntelligenceUI", "-Intelligence.Add", "YES"]
        app.launch()
        let add = app.buttons["Intelligence.Add"]
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        XCTAssertTrue(add.wait(for: \.isHittable, toEqual: true, timeout: 5))
        add.tap()
        let send = app.buttons["Intelligence.Send"]
        XCTAssertTrue(send.waitForExistence(timeout: 5))
        XCTAssertFalse(send.isEnabled)
        let input = app.descendants(matching: .any)["Intelligence.Input"]
        let emptyValue = input.value as? String
        app.typeText("Hello")
        XCTAssertTrue(send.isEnabled)
        XCTAssertEqual(input.value as? String, "Hello")
        send.tap()
        XCTAssertTrue(app.staticTexts["Hello"].waitForExistence(timeout: 5))
        XCTAssertEqual(input.value as? String, emptyValue)
        app.typeText("Next")
        XCTAssertEqual(input.value as? String, "Next")
        app.buttons["Intelligence.Close"].tap()
        XCTAssertTrue(add.waitForExistence(timeout: 5))
        XCTAssertFalse(send.exists)
    }
}
