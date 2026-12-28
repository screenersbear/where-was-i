import XCTest

/// Walks the app on a simulator with the made-up demo pack and keeps a screenshot of each page,
/// for the fresh-eyes review.
final class WhereUITests: XCTestCase {
    var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTest"]
    }

    /// Text on screen, alone or inside a button's label.
    func shows(_ text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    func snap(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testWalkThrough() throws {
        app.launch()
        if app.buttons["back-to-shelf"].waitForExistence(timeout: 3) { app.buttons["back-to-shelf"].tap() }
        XCTAssertTrue(app.staticTexts["shelf-title"].waitForExistence(timeout: 10))
        snap("01-shelf")

        app.buttons["open-guide"].tap()
        XCTAssertTrue(app.staticTexts["pack-title"].waitForExistence(timeout: 5))
        snap("02-pack-home")

        app.buttons["find-my-spot"].tap()
        XCTAssertTrue(app.buttons["show-me"].waitForExistence(timeout: 5))
        app.buttons["day-2"].tap()
        let started = app.buttons["status-river-Started"]
        XCTAssertTrue(started.waitForExistence(timeout: 5))
        started.tap()
        let scene = app.buttons["scene-river-2"]
        XCTAssertTrue(scene.waitForExistence(timeout: 5))
        scene.tap()
        snap("03-find-my-spot")
        app.buttons["show-me"].tap()

        XCTAssertTrue(app.staticTexts["Mending the Rowboat"].waitForExistence(timeout: 5), "find my spot should land on the reeds")
        snap("04-after-find-my-spot")

        app.buttons["done-next"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Night Crossing"].waitForExistence(timeout: 5), "done should move to the next step")
        XCTAssertTrue(app.descendants(matching: .any)["point-of-no-return"].exists, "warned before a step that closes things")
        snap("05-done-whats-next")

        XCTAssertFalse(app.buttons["flag-button"].exists, "flags were taken out")

        app.buttons["Side quests and progress"].tap()
        snap("07-side-quests")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        app.buttons["Ask a question"].tap()
        let field = app.textFields["ask-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Where is the reed flute?\n")
        XCTAssertTrue(app.staticTexts["answer"].waitForExistence(timeout: 10))
        let first = app.staticTexts["answer"].label
        sleep(3)
        XCTAssertEqual(app.staticTexts["answer"].label, first, "an answer must stay until he taps")
        snap("08-ask")
    }

    /// He types a quest name from his game's quest log and lands on his spot; a quest page answers questions.
    func testQuestLogPlacesHimAndQuestPageAnswers() throws {
        app.launch()
        if app.buttons["back-to-shelf"].waitForExistence(timeout: 3) { app.buttons["back-to-shelf"].tap() }
        XCTAssertTrue(app.buttons["open-guide"].waitForExistence(timeout: 10))
        app.buttons["open-guide"].tap()
        XCTAssertTrue(app.staticTexts["pack-title"].waitForExistence(timeout: 5))
        let findSpot = app.buttons["find-my-spot-start"].exists ? app.buttons["find-my-spot-start"] : app.buttons["find-my-spot"]
        XCTAssertTrue(findSpot.waitForExistence(timeout: 5))
        findSpot.tap()
        let field = app.textFields["questlog-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Island Bell")
        let row = app.buttons["questlog-q-island-bell"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        snap("17-questlog")
        app.buttons["place-on"].tap()
        XCTAssertTrue(app.staticTexts["Mending the Rowboat"].waitForExistence(timeout: 5),
                      "a quest that needs the Ferryman's Bell puts him on the next story step")
        snap("18-after-questlog")

        app.buttons["Side quests and progress"].tap()
        let quest = app.buttons["quest-q-island-bell"].firstMatch
        XCTAssertTrue(quest.waitForExistence(timeout: 5), "the quest he placed himself on is listed")
        quest.tap()
        let ask = app.textFields["page-ask-field"]
        XCTAssertTrue(ask.waitForExistence(timeout: 5))
        ask.tap()
        ask.typeText("where is it\n")
        XCTAssertTrue(app.staticTexts["page-answer"].waitForExistence(timeout: 5))
        snap("19-quest-ask")
        XCTAssertTrue(app.buttons["unstart-quest"].exists, "a quest he placed himself on counts as started")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["quest-q-island-bell"].firstMatch.waitForExistence(timeout: 5))
        snap("20-started-quests")
    }

    /// The game's own log, rebuilt: tabs like the game's, entries with what to do first, an Ask on each,
    /// and story steps further on kept hidden.
    func testGameLog() throws {
        app.launchArguments = ["-uiTest", "-seedDemoProgress"]
        app.launch()
        XCTAssertTrue(app.staticTexts["pack-title"].waitForExistence(timeout: 10))
        let story = app.buttons["log-tab-story"]
        XCTAssertTrue(story.waitForExistence(timeout: 5))
        story.tap()
        XCTAssertTrue(app.buttons["log-river-2"].waitForExistence(timeout: 5), "the step he's on is in the log")
        XCTAssertFalse(app.buttons["log-river-3"].exists, "a story step further on stays hidden")
        snap("21-log-main-quests")

        app.buttons["log-tab-side"].tap()
        let flute = app.buttons["log-q-reed-flute"]
        XCTAssertTrue(flute.waitForExistence(timeout: 5))
        let later = app.buttons["later-side-river"]
        if later.exists { later.tap() }
        snap("22-log-side-quests")

        app.buttons["ask-log-q-reed-flute"].tap()
        let ask = app.textFields["page-ask-field"]
        XCTAssertTrue(ask.waitForExistence(timeout: 5))
        ask.tap()
        ask.typeText("where is it\n")
        XCTAssertTrue(app.staticTexts["page-answer"].waitForExistence(timeout: 5))
        snap("23-log-ask")
        app.buttons["Done"].tap()
        XCTAssertTrue(flute.waitForExistence(timeout: 5))

        flute.tap()
        XCTAssertTrue(app.descendants(matching: .any)["giver-hours"].waitForExistence(timeout: 5), "when the giver is around")
        XCTAssertTrue(app.descendants(matching: .any)["quest-step-3"].exists, "the steps inside the quest")
        snap("28-quest-steps")
    }

    /// Swiping across the shelf turns it and never opens a book; only a tap opens one.
    func testShelfSwipeNeverOpensABook() throws {
        app.launchArguments = ["-uiTest", "-shelfDemo"]
        app.launch()
        if app.buttons["back-to-shelf"].waitForExistence(timeout: 3) { app.buttons["back-to-shelf"].tap() }
        XCTAssertTrue(app.staticTexts["shelf-title"].waitForExistence(timeout: 10))
        let cover = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'cover-'")).firstMatch
        XCTAssertTrue(cover.waitForExistence(timeout: 10))
        for _ in 0..<3 {
            cover.swipeLeft()
            cover.swipeRight()
        }
        let start = cover.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: -60, dy: 0)))
        XCTAssertFalse(app.staticTexts["pack-title"].waitForExistence(timeout: 2), "a swipe must not open a book")
        XCTAssertTrue(app.staticTexts["shelf-title"].exists)
        snap("27-shelf-after-swipes")
    }

    /// An area finished: the other areas come as choices in no fixed order, and picking one makes it current.
    func testFinishedAreaOffersChoices() throws {
        app.launchArguments = ["-uiTest", "-seedDemoProgress", "-seedAreaDone"]
        app.launch()
        let hills = app.buttons["area-start-hills-1"]
        XCTAssertTrue(hills.waitForExistence(timeout: 10), "the next area is offered")
        XCTAssertTrue(app.buttons["area-start-lantern-a"].exists, "and so is the other one")
        XCTAssertFalse(app.buttons["done-next"].exists, "no single next step is pushed on him")
        snap("25-area-choices")
        app.buttons["area-start-lantern-a"].tap()
        XCTAssertTrue(app.buttons["done-next"].waitForExistence(timeout: 5), "his pick becomes the step he's on")
        XCTAssertFalse(app.buttons["area-start-hills-1"].exists)
        snap("26-area-picked")
    }

    /// A story told in chapters: pick a chapter and scene, then switch to replay and list what was missed.
    func testChapterGameAndReplay() throws {
        app.launchArguments = ["-uiTest", "-chapterDemo"]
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
        snap("10-chapter-find-spot")
        app.buttons["show-me"].tap()
        XCTAssertTrue(app.staticTexts["Find the glass well"].waitForExistence(timeout: 5))
        snap("11-chapter-home")
        let quests = app.buttons["log-tab-quests"]
        XCTAssertTrue(quests.waitForExistence(timeout: 5))
        quests.tap()
        XCTAssertTrue(app.buttons["log-region-dunes"].waitForExistence(timeout: 5), "the chapter game's log goes region by region")
        XCTAssertTrue(app.buttons["log-region-dunes"].isSelected, "the log opens on the region he's in")
        snap("24-chapter-log-regions")

        app.buttons["Replaying"].tap()
        XCTAssertTrue(app.buttons["replay-check"].waitForExistence(timeout: 5))
        snap("12-replay-home")
        app.buttons["replay-check"].tap()
        app.buttons["chapter-3"].tap()
        let tick = app.buttons["tick-q-harbor-nets"]
        XCTAssertTrue(tick.waitForExistence(timeout: 5))
        tick.tap()
        snap("13-replay-check")
        app.buttons["show-missed"].tap()
        XCTAssertTrue(shows("Ferry card table").waitForExistence(timeout: 5))
        XCTAssertFalse(shows("Mend the nets").exists)
        snap("14-missed")
    }

    /// A game told by worlds: Find my spot asks for the world, which visit, then what's happening there.
    func testWorldsFindSpot() throws {
        app.launchArguments = ["-uiTest", "-chapterDemo", "-demoWorlds"]
        app.launch()
        if app.buttons["back-to-shelf"].waitForExistence(timeout: 3) { app.buttons["back-to-shelf"].tap() }
        XCTAssertTrue(app.buttons["open-guide"].waitForExistence(timeout: 10))
        app.buttons["open-guide"].tap()
        XCTAssertTrue(app.staticTexts["pack-title"].waitForExistence(timeout: 5))
        let start = app.buttons["find-my-spot-start"].exists ? app.buttons["find-my-spot-start"] : app.buttons["find-my-spot"]
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        start.tap()
        XCTAssertTrue(app.buttons["world-harbor"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["chapter-1"].exists, "it never asks for a chapter")
        snap("70-worlds-find-spot")
        app.buttons["world-harbor"].tap()
        XCTAssertTrue(app.buttons["visit-4"].waitForExistence(timeout: 5), "a world with two visits asks which")
        app.buttons["visit-4"].tap()
        XCTAssertTrue(app.buttons["scene-c4-2"].waitForExistence(timeout: 5))
        snap("71-worlds-visit")
        app.buttons["world-dunes"].tap()
        let scene = app.buttons["scene-c2-2"]
        XCTAssertTrue(scene.waitForExistence(timeout: 5), "one visit goes straight to what's happening there")
        scene.tap()
        XCTAssertTrue(app.staticTexts["Find the glass well"].waitForExistence(timeout: 5))
        snap("72-worlds-home")
        let chapterWords = NSPredicate(format: "label CONTAINS[c] 'chapter'")
        XCTAssertEqual(app.staticTexts.matching(chapterWords).count, 0, "nothing on the page says chapter")
    }

    /// Opening the app again must show the same place: progress is read back from the phone.
    /// Both made-up books on the shelf, turned once, so a reviewer sees the 3D shelf with two covers.
    func testShelfTurns() throws {
        app.launchArguments = ["-uiTest", "-shelfDemo"]
        app.launch()
        if app.buttons["back-to-shelf"].waitForExistence(timeout: 3) { app.buttons["back-to-shelf"].tap() }
        XCTAssertTrue(app.staticTexts["shelf-title"].waitForExistence(timeout: 10))
        snap("15-shelf-two-books")
        app.swipeRight()
        sleep(1)
        snap("16-shelf-turned")
        XCTAssertTrue(app.buttons["open-guide"].exists)
    }

    func testProgressSurvivesRelaunch() throws {
        app.launchArguments = ["-uiTest", "-seedDemoProgress"]
        app.launch()
        app.terminate()
        app.launchArguments = ["-uiTest"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Mending the Rowboat"].waitForExistence(timeout: 10))
        snap("09-after-relaunch")
    }
}
