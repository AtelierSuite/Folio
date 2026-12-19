import FoundationModels
import XCTest

final class IntelligenceSchedulingTests: XCTestCase {
    @MainActor
    func testRemindsWhenTheCurrentEventEnds() throws {
        let app = try launch(currentEvents: 1)
        send("今のイベントが終わったあと、コンビニに寄るようリマインドしてくれ", in: app)
        assertReminder(titled: "コンビニ", minutesFromLaunch: 20, in: app)
    }

    @MainActor
    func testRemindsWhenTheCurrentEventEndsInOtherWords() throws {
        let app = try launch(currentEvents: 1)
        send("Once the meeting I'm in wraps up, ping me to grab coffee", in: app)
        assertReminder(titled: "offee", minutesFromLaunch: 20, in: app)
    }

    @MainActor
    func testAsksWhichEventWhenTwoAreHappening() throws {
        let app = try launch(currentEvents: 2)
        send("今のイベントが終わったあと、コンビニに寄るようリマインドしてくれ", in: app)
        let question = app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'Team Sync'")).firstMatch
        XCTAssertTrue(question.waitForExistence(timeout: 120))
        XCTAssertTrue(question.label.contains("Design Review"), question.label)
        XCTAssertFalse(app.buttons["Intelligence.OpenReminder"].exists)
        send("Team Sync", in: app)
        assertReminder(titled: "コンビニ", minutesFromLaunch: 25, in: app)
    }

    @MainActor
    private func launch(currentEvents: Int) throws -> XCUIApplication {
        guard #available(iOS 27, *), SystemLanguageModel.default.isAvailable else {
            throw XCTSkip("Apple Intelligence is unavailable")
        }
        let app = XCUIApplication()
        app.launchArguments += [
            "-FolioSkipOnboarding", "-Intelligence.Add", "YES", "-SeedCurrentTestEvents", "\(currentEvents)",
            "-AppleLanguages", "(en)", "-AppleLocale", "en_US"
        ]
        launched = .now
        app.launch()
        let add = app.buttons["Intelligence.Add"]
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        add.tap()
        XCTAssertTrue(app.buttons["Intelligence.Send"].waitForExistence(timeout: 5))
        return app
    }

    @MainActor
    private func send(_ request: String, in app: XCUIApplication) {
        app.typeText(request)
        let send = app.buttons["Intelligence.Send"]
        XCTAssertTrue(send.wait(for: \.isEnabled, toEqual: true, timeout: 60))
        send.tap()
    }

    @MainActor
    private func assertReminder(titled title: String, minutesFromLaunch: Double, in app: XCUIApplication) {
        let card = app.buttons["Intelligence.OpenReminder"]
        XCTAssertTrue(card.waitForExistence(timeout: 120))
        XCTAssertEqual(app.buttons.matching(identifier: "Intelligence.OpenReminder").count, 1)
        XCTAssertTrue(card.label.contains(title), card.label)
        let sinceFiveMinuteMark = launched.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 300)
        let end = launched.addingTimeInterval(minutesFromLaunch * 60 - sinceFiveMinuteMark)
        let times = [0, 300].map { offset in
            end.addingTimeInterval(offset).formatted(.dateTime.hour(.defaultDigits(amPM: .omitted)).minute())
        }
        XCTAssertTrue(times.contains { card.label.contains($0) }, card.label)
    }

    private var launched = Date.now
}
