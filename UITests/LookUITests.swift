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

    private func any(_ id: String) -> XCUIElement { app.descendants(matching: .any)[id] }

    /// Lightning Returns on the demo book's clock days: the quest menu with the doomsday clock, the hand on
    /// the quest he's on and its QUEST INFORMATION panel, then a side quest's panel and its full page.
    func testLightningReturnsLook() throws {
        app.launchArguments = ["-uiTest", "-seedDemoProgress", "-demoLook", "lr"]
        app.launch()
        XCTAssertTrue(app.staticTexts["pack-title"].waitForExistence(timeout: 10))
        XCTAssertTrue(any("doomsday-clock").waitForExistence(timeout: 5), "the Day plate and clock sit at the top")
        app.buttons["log-tab-story"].tap()
        XCTAssertTrue(app.buttons["log-river-2"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["log-river-2"].isSelected, "the cursor starts on the step he's on")
        XCTAssertTrue(app.buttons["done-next"].waitForExistence(timeout: 5), "the panel can move him on")
        snap("34-look-lr-main")
        app.buttons["log-tab-side"].tap()
        let flute = app.buttons["log-q-reed-flute"]
        XCTAssertTrue(flute.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["menu-ask"].exists, "the hint bar along the bottom asks about the picked quest")
        snap("54-lr-log")
        flute.tap()
        XCTAssertTrue(any("menu-objective-3").waitForExistence(timeout: 5), "the panel lists the quest's objectives")
        snap("35-look-lr-side")
        app.buttons["menu-open"].tap()
        XCTAssertTrue(any("quest-step-3").waitForExistence(timeout: 5), "the full quest page still opens")
        snap("36-look-lr-quest")
        app.terminate()
    }

    /// The chapter demo book in Rebirth's or Red Dead's look: placed in chapter 2 with Find my spot, then
    /// the story list and a region's quests with the picked quest's panel open.
    private func chapterLook(_ look: String, number: Int, log: String) {
        app.launchArguments = ["-uiTest", "-chapterDemo", "-demoLook", look]
        app.launch()
        if app.buttons["back-to-shelf"].waitForExistence(timeout: 3) { app.buttons["back-to-shelf"].tap() }
        XCTAssertTrue(app.buttons["open-guide"].waitForExistence(timeout: 10))
        app.buttons["open-guide"].tap()
        XCTAssertTrue(app.staticTexts["pack-title"].waitForExistence(timeout: 5))
        if app.buttons["First playthrough"].exists { app.buttons["First playthrough"].tap() }
        app.buttons["find-my-spot"].tap()
        app.buttons["chapter-2"].tap()
        let scene = app.buttons["scene-c2-2"]
        XCTAssertTrue(scene.waitForExistence(timeout: 5))
        scene.tap()
        app.buttons["show-me"].tap()
        XCTAssertTrue(any("menu-detail").waitForExistence(timeout: 5), "home is the game's menu with a panel open")
        snap("\(number)-look-\(look)-main")
        app.buttons["log-tab-quests"].tap()
        XCTAssertTrue(any("log-region-dunes").waitForExistence(timeout: 5), "the log goes region by region")
        let goat = app.buttons["log-q-dunes-lost-goat"]
        XCTAssertTrue(goat.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["menu-ask"].exists, "the hint bar along the bottom asks about the picked quest")
        snap(log)
        goat.tap()
        XCTAssertTrue(goat.isSelected)
        XCTAssertTrue(app.buttons["menu-open"].waitForExistence(timeout: 5))
        snap("\(number + 1)-look-\(look)-quests")
        app.buttons["log-tab-world"].tap()
        XCTAssertTrue(app.buttons["log-tab-world"].isSelected)
        snap("\(number + 2)-look-\(look)-world")
        app.terminate()
    }

    func testRebirthLook() throws { chapterLook("rebirth", number: 37, log: "55-rebirth-log") }
    func testRedDeadLook() throws { chapterLook("rdr2", number: 40, log: "56-rdr2-log") }

    /// A boss page dressed in Lightning Returns' and Red Dead's looks, so full pages match the menus.
    func testBossPageInEachLook() throws {
        for (look, shot) in [("lr", "46-look-lr-boss"), ("rdr2", "47-look-rdr2-boss")] {
            app.terminate()
            app.launchArguments = ["-uiTest", "-seedDemoProgress", "-demoLook", look]
            app.launch()
            XCTAssertTrue(app.staticTexts["pack-title"].waitForExistence(timeout: 10))
            app.buttons["bosses-and-builds"].tap()
            XCTAssertTrue(app.buttons["guide-g-reed-snapper"].waitForExistence(timeout: 5))
            app.buttons["guide-g-reed-snapper"].tap()
            XCTAssertTrue(app.staticTexts["guide-title"].waitForExistence(timeout: 5))
            snap(shot)
        }
    }
}
