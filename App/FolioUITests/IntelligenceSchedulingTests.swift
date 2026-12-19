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
    func testIgnoresUnrelatedEventTitlesInTheRequest() throws {
        let app = try launch(currentEvents: 1, upcoming: "Call|Lunch")
        send("Remind me to call Sam when my current meeting ends", in: app)
        assertReminder(titled: "Sam", minutesFromLaunch: 20, in: app)
    }

    @MainActor
    func testAsksWhenANamedEventIsMissingDuringAnotherEvent() throws {
        let app = try launch(currentEvents: 1)
        send("歯医者のあとに薬局に寄るようリマインドして", in: app)
        assertQuestion("I couldn’t find the event you mean", in: app)
    }

    @MainActor
    func testAsksWhenTheCalendarIsEmpty() throws {
        let app = try launch(currentEvents: 0, upcoming: "")
        send("Remind me to stretch after my next meeting", in: app)
        assertQuestion("I couldn’t find the event you mean", in: app)
    }

    @MainActor
    func testSavesNothingWhenTheAnswerRejectsAnEvent() throws {
        let app = try launch(currentEvents: 2)
        send("Remind me to buy milk when my current meeting is over", in: app)
        assertQuestion("Team Sync", in: app)
        send("Not Team Sync", in: app)
        assertQuestion("nothing was saved", in: app)
    }

    @MainActor
    func testSavesNothingWhenATimeQuestionIsDeclined() throws {
        let app = try launch(currentEvents: 0)
        send("今のイベントが終わったあと、コンビニに寄るようリマインドしてくれ", in: app)
        assertQuestion("No event is happening right now", in: app)
        send("やっぱりいいや", in: app)
        assertQuestion("nothing was saved", in: app)
    }

    @MainActor
    func testAcceptsAFullWidthOrdinalAnswer() throws {
        let app = try launch(currentEvents: 2)
        send("Remind me to buy milk when my current meeting is over", in: app)
        assertQuestion("Team Sync", in: app)
        send("２番目", in: app)
        assertReminder(titled: "ilk", minutesFromLaunch: 25, in: app)
    }

    @MainActor
    func testKeepsAnOffsetGivenInWords() throws {
        let app = try launch(currentEvents: 1)
        send("Remind me to send the deck five minutes before this meeting ends", in: app)
        assertReminder(titled: "deck", minutesFromLaunch: 15, in: app)
    }

    @MainActor
    func testFindsAnEventByPartOfItsName() throws {
        let app = try launch(currentEvents: 1)
        send("Block 30 minutes for a debrief right after lunch with Aiko", in: app)
        let card = app.buttons["Intelligence.OpenEvent"]
        XCTAssertTrue(card.waitForExistence(timeout: 120))
        let clock = DateFormatter()
        clock.locale = Locale(identifier: "en_US_POSIX")
        clock.dateFormat = "h:mm"
        for minutes in [120.0, 150.0] {
            let time = clock.string(from: launched.addingTimeInterval(minutes * 60))
            XCTAssertTrue(card.label.contains(time), "Expected \(time) in \(card.label)")
        }
    }

    @MainActor
    func testKeepsAStatedEndTime() throws {
        let app = try launch(currentEvents: 1)
        send("Team standup tomorrow 9:30 to 10", in: app)
        let card = app.buttons["Intelligence.OpenEvent"]
        XCTAssertTrue(card.waitForExistence(timeout: 120))
        XCTAssertTrue(card.label.contains("9:30") && card.label.contains("10:00"), card.label)
    }

    @MainActor
    func testSetsNoReminderForAnAlarmRequest() throws {
        let app = try launch(currentEvents: 1)
        send("Set an alarm for when this meeting ends", in: app)
        assertQuestion("Folio isn’t allowed to set alarms", in: app)
    }

    @MainActor
    func testKeepsAlarmIntentWhenProvidingATime() throws {
        let app = try launch(currentEvents: 0)
        send("Set an alarm for when this meeting ends", in: app)
        assertQuestion("No event is happening right now", in: app)
        send("Tomorrow at 8:00am", in: app)
        assertQuestion("Folio isn’t allowed to set alarms", in: app)
    }

    @MainActor
    private func assertQuestion(_ text: String, in app: XCUIApplication) {
        let question = app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
        XCTAssertTrue(question.waitForExistence(timeout: 120), text)
        XCTAssertFalse(app.buttons["Intelligence.OpenReminder"].exists)
        XCTAssertFalse(app.buttons["Intelligence.OpenEvent"].exists)
    }

    @MainActor
    private func launch(currentEvents: Int, upcoming: String? = nil) throws -> XCUIApplication {
        guard #available(iOS 27, *), SystemLanguageModel.default.isAvailable else {
            throw XCTSkip("Apple Intelligence is unavailable")
        }
        let app = XCUIApplication()
        launched = Date(timeIntervalSince1970: floor(Date.now.timeIntervalSince1970 / 60) * 60)
        app.launchArguments += [
            "-FolioSkipOnboarding", "-Intelligence.Add", "YES", "-SchedulingTestCount", "\(currentEvents)",
            "-SchedulingTestTime", "\(launched.timeIntervalSince1970)",
            "-AppleLanguages", "(en)", "-AppleLocale", "en_US"
        ] + (upcoming.map { ["-SchedulingTestUpcoming", $0] } ?? [])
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
