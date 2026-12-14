import XCTest

/// Each game's look on the made-up demo book: the log's tabs and entries dressed like Lightning Returns',
/// Rebirth's and Red Dead Redemption 2's own menus. A reviewer sets these next to the game screenshots.
final class LookUITests: XCTestCase {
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

    private func showLook(_ look: String, number: Int) {
        app.launchArguments = ["-uiTest", "-seedDemoProgress", "-demoLook", look]
        app.launch()
        XCTAssertTrue(app.staticTexts["pack-title"].waitForExistence(timeout: 10))
        let story = app.buttons["log-tab-story"]
        XCTAssertTrue(story.waitForExistence(timeout: 5))
        story.tap()
        XCTAssertTrue(app.buttons["log-river-2"].waitForExistence(timeout: 5), "the log still works in this look")
        snap("\(number)-look-\(look)-main")
        app.buttons["log-tab-side"].tap()
        let flute = app.buttons["log-q-reed-flute"]
        XCTAssertTrue(flute.waitForExistence(timeout: 5))
        let done = app.buttons["done-side-river"]
        if done.exists { done.tap() }
        snap("\(number + 1)-look-\(look)-side")
        flute.tap()
        XCTAssertTrue(app.descendants(matching: .any)["quest-step-3"].waitForExistence(timeout: 5),
                      "a quest page still opens in this look")
        snap("\(number + 2)-look-\(look)-quest")
        app.terminate()
    }

    func testLightningReturnsLook() throws { showLook("lr", number: 34) }
    func testRebirthLook() throws { showLook("rebirth", number: 37) }
    func testRedDeadLook() throws { showLook("rdr2", number: 40) }
}
