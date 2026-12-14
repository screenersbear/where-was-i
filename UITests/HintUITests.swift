import XCTest

/// Don't-miss hints on the home page, their full page, and in a game's look.
final class HintUITests: XCTestCase {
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

    /// Scrolls the page until the element is on screen, or gives up after a few swipes.
    private func reveal(_ element: XCUIElement) {
        var tries = 0
        while !(element.exists && element.isHittable) && tries < 8 {
            app.swipeUp()
            tries += 1
        }
    }

    func testDontMissOnHomeAndItsPage() throws {
        app.launchArguments = ["-uiTest", "-seedDemoProgress"]
        app.launch()
        XCTAssertTrue(app.staticTexts["pack-title"].waitForExistence(timeout: 10))
        let weir = app.buttons["hint-hint-demo-weir"]
        reveal(weir)
        XCTAssertTrue(weir.exists, "the river's hidden fight shows while he's on the river")
        XCTAssertFalse(app.buttons["hint-hint-demo-crow"].exists, "the tower's hint waits until he gets there")
        weir.tap()
        XCTAssertEqual(weir.value as? String, "Open")
        snap("57-dont-miss")
        let all = app.buttons["all-hints"]
        let page = app.descendants(matching: .any)["hints-page"]
        // The button can sit just under the bottom bar after a swipe, so try again a couple of times.
        for _ in 0..<3 where !page.exists {
            reveal(all)
            if all.isHittable { all.tap() } else { app.swipeUp() }
            _ = page.waitForExistence(timeout: 4)
        }
        XCTAssertTrue(page.waitForExistence(timeout: 5), "All hints opens the full hints page")
        XCTAssertTrue(app.buttons["hint-hint-demo-kite"].waitForExistence(timeout: 5), "the full page lists every area")
        XCTAssertFalse(app.buttons["hint-hint-demo-crow"].exists)
        snap("58-hints-page")
    }

    func testDontMissInRebirthLook() throws {
        app.launchArguments = ["-uiTest", "-seedDemoProgress", "-demoLook", "rebirth"]
        app.launch()
        XCTAssertTrue(app.staticTexts["pack-title"].waitForExistence(timeout: 10))
        // The hints sit in the strip under the header, folded into one line until it's opened.
        let extras = app.buttons["menu-extras"]
        XCTAssertTrue(extras.waitForExistence(timeout: 5))
        XCTAssertTrue(extras.label.contains("Don't miss"), extras.label)
        extras.tap()
        let card = app.descendants(matching: .any)["dont-miss"]
        reveal(card)
        XCTAssertTrue(card.exists, "the game look shows the hints for the region on screen")
        let toggle = app.buttons["dont-miss-toggle"]
        XCTAssertTrue(toggle.exists, "in a game look the hints fold into one line")
        XCTAssertFalse(app.buttons["all-hints"].exists, "folded, it keeps the quest list in place")
        snap("59-dont-miss-rebirth")
        toggle.tap()
        XCTAssertTrue(app.buttons["all-hints"].waitForExistence(timeout: 5), "a tap opens the hints")
        XCTAssertEqual(toggle.value as? String, "Open")
    }
}
