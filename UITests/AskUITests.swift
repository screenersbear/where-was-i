import XCTest

/// Ask with real questions, the How the game works page, and the difficulty question on first open.
final class AskUITests: XCTestCase {
    var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    func snap(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func ask(_ question: String) -> String {
        let field = app.textFields["ask-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        let clear = app.buttons["ask-clear"]
        if clear.isHittable { clear.tap() }
        field.tap()
        field.typeText(question + "\n")
        let answer = app.staticTexts["answer"]
        XCTAssertTrue(answer.waitForExistence(timeout: 10))
        return answer.label
    }

    func testAskAnswersRealQuestions() throws {
        app.launchArguments = ["-uiTest", "-seedDemoProgress"]
        app.launch()
        XCTAssertTrue(app.staticTexts["pack-title"].waitForExistence(timeout: 10))
        app.buttons["Ask a question"].tap()

        let stronger = ask("How do I level up? How do I get stronger?")
        XCTAssertTrue(stronger.contains("only goes up when you finish a quest"), stronger)
        XCTAssertFalse(app.buttons["ask-place"].exists, "a question about the game's rules shouldn't hand back a quest")
        snap("29-ask-stronger")

        let time = ask("how do I get more time")
        XCTAssertTrue(time.contains("add a day"), time)
        snap("30-ask-more-time")

        let potions = ask("where do I buy potions")
        XCTAssertTrue(potions.contains("general store"), potions)
        snap("31-ask-potions")

        let flute = ask("Where is the reed flute?")
        XCTAssertTrue(flute.contains("Reed Flute"), flute)
        XCTAssertTrue(app.buttons["ask-place"].exists, "a quest by name still opens its page")
    }

    func testDifficultyAskedOnceAndChangeable() throws {
        // Fresh demo progress with no difficulty, opened straight into the game.
        app.launchArguments = ["-uiTest", "-askDifficulty", "-seedDemoProgress"]
        app.launch()
        XCTAssertTrue(app.staticTexts["difficulty-ask"].waitForExistence(timeout: 10), "first open asks the difficulty")
        snap("32-difficulty-ask")
        app.buttons["difficulty-Normal"].tap()
        XCTAssertFalse(app.staticTexts["difficulty-ask"].waitForExistence(timeout: 2))

        app.buttons["how-it-works"].tap()
        XCTAssertTrue(app.staticTexts["how-title"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["how-f-stronger"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["how-f-hard-potions"].exists, "Hard notes stay hidden on Normal")
        app.buttons["difficulty-Hard"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["how-f-hard-potions"].waitForExistence(timeout: 3))
        snap("33-how-it-works-hard")

        app.terminate()
        app.launchArguments = ["-uiTest", "-askDifficulty"]
        app.launch()
        XCTAssertTrue(app.staticTexts["pack-title"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["difficulty-ask"].waitForExistence(timeout: 3), "it only asks once")
    }

    /// Bosses and builds: the fight he's on shows its page, the one ahead stays hidden, and Ask answers from it.
    func testBossPagesOpenAndAskAnswersFromThem() throws {
        app.launchArguments = ["-uiTest", "-seedDemoProgress"]
        app.launch()
        XCTAssertTrue(app.staticTexts["pack-title"].waitForExistence(timeout: 10))
        let contents = app.buttons["bosses-and-builds"]
        if !contents.waitForExistence(timeout: 3) || !contents.isHittable { app.swipeUp() }
        contents.tap()
        let snapper = app.buttons["guide-g-reed-snapper"]
        XCTAssertTrue(snapper.waitForExistence(timeout: 5), "the boss he's facing has a page")
        XCTAssertFalse(app.buttons["guide-g-tower-crow"].exists, "a boss further on stays hidden")
        XCTAssertTrue(app.buttons["guide-g-build-runner"].exists)
        snap("43-bosses-and-builds")
        snapper.tap()
        XCTAssertTrue(app.staticTexts["guide-title"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["guide-section-1"].exists)
        snap("44-boss-page")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["Ask a question"].waitForExistence(timeout: 5))
        app.buttons["Ask a question"].tap()
        let weak = ask("What is the Reed Snapper weak to?")
        XCTAssertTrue(weak.contains("Fire"), weak)
        XCTAssertTrue(app.buttons["ask-open-guide"].exists, "the answer opens the boss page")
        snap("45-ask-boss")
        let crow = ask("How do I beat the Tower Crow?")
        XCTAssertFalse(crow.contains("Arrows"), "Ask doesn't give away a boss further on: \(crow)")
    }
}
