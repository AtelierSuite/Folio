#if DEBUG && targetEnvironment(simulator)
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
    func testAcceptsAnOrdinalAnswer() throws {
        let app = try launch(currentEvents: 2)
        send("Remind me to buy milk when my current meeting is over", in: app)
        let question = app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'Team Sync'")).firstMatch
        XCTAssertTrue(question.waitForExistence(timeout: 120))
        send("the second one", in: app)
        assertReminder(titled: "ilk", minutesFromLaunch: 25, in: app)
    }

    @MainActor
    func testCountsBackFromTheEndOfTheCurrentEvent() throws {
        let app = try launch(currentEvents: 1)
        send("この会議が終わる5分前に、資料を送るようリマインドして", in: app)
        assertReminder(titled: "資料", minutesFromLaunch: 15, in: app)
    }

    @MainActor
    func testCountsBackFromANamedEvent() throws {
        let app = try launch(currentEvents: 1)
        send("Remind me to call Sam 10 minutes before Design Review ends", in: app)
        assertReminder(titled: "Sam", minutesFromLaunch: 10, in: app)
    }

    @MainActor
    func testAsksForATimeWhenNoEventIsHappening() throws {
        let app = try launch(currentEvents: 0)
        send("今のイベントが終わったあと、コンビニに寄るようリマインドしてくれ", in: app)
        let question = app.staticTexts.containing(
            NSPredicate(format: "label CONTAINS 'No event is happening right now'")
        ).firstMatch
        XCTAssertTrue(question.waitForExistence(timeout: 120))
        XCTAssertFalse(app.buttons["Intelligence.OpenReminder"].exists)
    }

    @MainActor
    func testKeepsAStatedTime() throws {
        let app = try launch(currentEvents: 1)
        send("Remind me to call mum tomorrow at 9:13am", in: app)
        let card = app.buttons["Intelligence.OpenReminder"]
        XCTAssertTrue(card.waitForExistence(timeout: 120))
        XCTAssertTrue(card.label.contains("9:13"), card.label)
    }

    @MainActor
    private func launch(currentEvents: Int) throws -> XCUIApplication {
        guard #available(iOS 27, *), SystemLanguageModel.default.isAvailable else {
            throw XCTSkip("Apple Intelligence is unavailable")
        }
        let app = XCUIApplication()
        launched = Date(timeIntervalSince1970: floor(Date.now.timeIntervalSince1970 / 60) * 60)
        app.launchArguments += [
            "-FolioSkipOnboarding", "-Intelligence.Add", "YES", "-SchedulingTestCount", "\(currentEvents)",
            "-SchedulingTestTime", "\(launched.timeIntervalSince1970)",
            "-AppleLanguages", "(en)", "-AppleLocale", "en_US"
        ]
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
        let end = launched.addingTimeInterval(minutesFromLaunch * 60)
        let time = end.formatted(.dateTime.hour().minute().locale(Locale(identifier: "en_US")))
        XCTAssertTrue(card.label.contains(time), "Expected \(time) in \(card.label)")
    }

    private var launched = Date.now
}
#endif
