import XCTest

/// The story log by chapter, in Red Dead's look on the made-up demo book: finished chapters fold away,
/// and the chapter's name at the top opens the chapter he's in.
final class ChapterUITests: XCTestCase {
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

    /// Opens the demo book in a look and places him at chapter 2's second part, first playthrough.
    private func placeInChapterTwo(_ look: String) {
        app.launchArguments = ["-uiTest", "-chapterDemo", "-demoLook", look]
        app.launch()
        if app.buttons["back-to-shelf"].waitForExistence(timeout: 3) { app.buttons["back-to-shelf"].tap() }
        XCTAssertTrue(app.buttons["open-guide"].waitForExistence(timeout: 10))
        app.buttons["open-guide"].tap()
        XCTAssertTrue(app.staticTexts["pack-title"].waitForExistence(timeout: 5))
        let strip = app.buttons["menu-extras"]
        if strip.waitForExistence(timeout: 3), (strip.value as? String) != "Open" { strip.tap() }
        if app.buttons["First playthrough"].exists { app.buttons["First playthrough"].tap() }
        app.buttons["find-my-spot"].tap()
        app.buttons["chapter-2"].tap()
        XCTAssertTrue(app.buttons["scene-c2-2"].waitForExistence(timeout: 5))
        app.buttons["scene-c2-2"].tap()
        app.buttons["show-me"].tap()
    }

    /// Finished chapters fold away in the story log: placed in chapter 2, chapter 1 starts folded,
    /// a tap on its heading opens it and another folds it again.
    func testFinishedChapterFolds() throws {
        placeInChapterTwo("rdr2")
        let story = app.buttons["log-tab-story"]
        XCTAssertTrue(story.waitForExistence(timeout: 5))
        story.tap()
        let one = app.buttons["group-story-ch1"]
        XCTAssertTrue(one.waitForExistence(timeout: 5))
        XCTAssertEqual(one.value as? String, "Folded", "a finished chapter starts folded")
        XCTAssertFalse(app.buttons["log-c1-1"].exists, "its steps are tucked away")
        XCTAssertEqual(app.buttons["group-story-ch2"].value as? String, "Open", "the chapter he's in stays open")
        snap("58-chapter-folded")
        one.tap()
        XCTAssertTrue(app.buttons["log-c1-1"].waitForExistence(timeout: 5), "a tap on the heading opens it")
        XCTAssertEqual(one.value as? String, "Open")
        one.tap()
        XCTAssertTrue(app.buttons["log-c1-1"].waitForNonExistence(timeout: 5), "another tap folds it again")
        app.terminate()
    }

    /// The chapter's name at the top opens the chapter he's in, in each look that has chapters: the story
    /// with his chapter open and his part picked. The small button beside it still opens the chapter switch.
    func testChapterNameOpensHisChapter() throws {
        for (look, shot, top) in [("rdr2", "60-chapter-name-rdr2", "65-chapter-name-top-rdr2"),
                                  ("rebirth", "61-chapter-name-rebirth", "66-chapter-name-top-rebirth")] {
            app.terminate()
            placeInChapterTwo(look)
            let name = app.buttons["open-chapter"]
            XCTAssertTrue(name.waitForExistence(timeout: 5), "the chapter's name is a button")
            XCTAssertTrue(app.buttons["open-chapter-switch"].exists, "changing chapter sits beside it")
            snap(top)
            name.tap()
            let two = app.buttons["group-story-ch2"]
            XCTAssertTrue(two.waitForExistence(timeout: 5))
            XCTAssertEqual(two.value as? String, "Open", "his chapter is open")
            XCTAssertEqual(app.buttons["group-story-ch1"].value as? String, "Folded")
            XCTAssertTrue(app.buttons["log-c2-2"].isSelected, "the cursor is on his part")
            snap(shot)
            // The story scrolled his chapter to the top, past the header: go back up to the button.
            let swap = app.buttons["open-chapter-switch"]
            for _ in 0..<4 where !swap.isHittable { app.scrollViews.firstMatch.swipeDown() }
            swap.tap()
            XCTAssertTrue(app.descendants(matching: .any)["chapter-switch"].waitForExistence(timeout: 5),
                          "the small button opens the chapter switch")
        }
        app.terminate()
    }
}
