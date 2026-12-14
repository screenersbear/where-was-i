import XCTest

/// Each game's look on the made-up demo book: the log's tabs and entries dressed like Lightning Returns',
/// Rebirth's and Red Dead Redemption 2's own menus. A reviewer sets these next to the game screenshots.
extension XCUIElement {
    /// Opens a log entry's panel. A tap on the entry whose panel is already open closes it, so tap again then.
    func openRow() {
        tap()
        if (value as? String) != "Open" { tap() }
    }
}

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

    /// Opens the folded strip under a game menu's header (the guide's pages, the playthrough switch,
    /// Previously and the hints), if it's closed.
    private func openExtras() {
        let strip = app.buttons["menu-extras"]
        if strip.waitForExistence(timeout: 3), (strip.value as? String) != "Open" { strip.tap() }
    }

    /// Folds that strip away again, if it's open, so the list sits right under the tabs.
    private func closeExtras() {
        let strip = app.buttons["menu-extras"]
        if strip.waitForExistence(timeout: 3), (strip.value as? String) == "Open" { strip.tap() }
    }

    /// Lightning Returns on the demo book's clock days: the quest menu with the doomsday clock, the hand on
    /// the quest he's on and its QUEST INFORMATION panel, then a side quest's panel and its full page.
    func testLightningReturnsLook() throws {
        app.launchArguments = ["-uiTest", "-seedDemoProgress", "-demoLook", "lr"]
        app.launch()
        XCTAssertTrue(app.staticTexts["pack-title"].waitForExistence(timeout: 10))
        XCTAssertTrue(any("doomsday-clock").waitForExistence(timeout: 5), "the Day plate and clock sit at the top")
        let extras = app.buttons["menu-extras"]
        XCTAssertTrue(extras.waitForExistence(timeout: 5), "the pages, Previously and hints fold into one strip")
        XCTAssertEqual(extras.value as? String, "Closed", "with progress the strip starts closed")
        XCTAssertFalse(app.buttons["My stats"].exists, "folded, the pages strip keeps the list high")
        XCTAssertTrue(app.buttons["log-tab-story"].isHittable, "the tabs sit right under the header")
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
        flute.openRow()
        XCTAssertTrue(any("menu-objective-3").waitForExistence(timeout: 5), "the panel lists the quest's objectives")
        snap("35-look-lr-side")
        app.buttons["menu-open"].tap()
        XCTAssertTrue(any("quest-step-3").waitForExistence(timeout: 5), "the full quest page still opens")
        snap("36-look-lr-quest")
        app.terminate()
    }

    /// Lightning Returns' top row, as on the board: the way back at the left, the Day plate, days left and the
    /// ring clock at the right, the region's name over the column heads; then the Canvas of Prayers tab.
    func testLightningReturnsHeaderAndCanvas() throws {
        app.launchArguments = ["-uiTest", "-seedDemoProgress", "-demoLook", "lr"]
        app.launch()
        XCTAssertTrue(app.staticTexts["pack-title"].waitForExistence(timeout: 10))
        XCTAssertTrue(any("doomsday-clock").waitForExistence(timeout: 5), "the Day plate and ring clock sit at the top right")
        XCTAssertTrue(app.buttons["back-to-shelf"].exists, "the way back to the shelf stays at the top left")
        app.buttons["log-tab-side"].tap()
        XCTAssertTrue(app.buttons["log-q-reed-flute"].waitForExistence(timeout: 5))
        snap("62-lr-header")
        let canvas = app.buttons["log-tab-canvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 5), "a book with Canvas of Prayers quests has a Canvas tab")
        canvas.tap()
        XCTAssertTrue(app.buttons["log-tab-canvas"].isSelected)
        XCTAssertTrue(app.buttons["log-cv-lamp-oil"].waitForExistence(timeout: 5), "the tab lists the Canvas quests")
        snap("63-lr-canvas")
        app.terminate()
    }

    /// Rebirth's one tab strip at the top: Story, Quests, Map, the same on every tab and on the map, where
    /// another tab goes back to the log on that tab.
    func testRebirthTabStrip() throws {
        app.launchArguments = ["-uiTest", "-seedDemoProgress", "-demoLook", "rebirth"]
        app.launch()
        XCTAssertTrue(app.staticTexts["pack-title"].waitForExistence(timeout: 10))
        let story = app.buttons["log-tab-story"]
        XCTAssertTrue(story.waitForExistence(timeout: 5))
        XCTAssertTrue(story.label.hasPrefix("Story"), story.label)
        XCTAssertTrue(app.buttons["log-tab-side"].exists)
        XCTAssertTrue(app.buttons["log-tab-map"].exists, "Map sits in the strip")
        app.buttons["log-tab-side"].tap()
        XCTAssertTrue(app.buttons["log-tab-side"].isSelected)
        XCTAssertTrue(app.buttons["log-tab-story"].exists && app.buttons["log-tab-map"].exists, "the strip stays the same")
        XCTAssertTrue(app.buttons["log-q-reed-flute"].waitForExistence(timeout: 5))
        if app.buttons["menu-map"].exists {
            XCTAssertFalse(app.buttons["show-on-map"].exists, "Show on map shows once, in the bar along the bottom")
        }
        snap("64-rebirth-tabs")
        app.buttons["log-tab-map"].tap()
        XCTAssertTrue(any("quest-map").waitForExistence(timeout: 5))
        let back = app.buttons["map-tab-story"]
        XCTAssertTrue(back.waitForExistence(timeout: 5), "the map has the same strip")
        XCTAssertTrue(app.buttons["map-tab-map"].isSelected)
        back.tap()
        XCTAssertTrue(app.buttons["log-tab-story"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["log-tab-story"].isSelected, "the map's strip goes back to the log on that tab")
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
        openExtras()
        if app.buttons["First playthrough"].exists { app.buttons["First playthrough"].tap() }
        app.buttons["find-my-spot"].tap()
        app.buttons["chapter-2"].tap()
        let scene = app.buttons["scene-c2-2"]
        XCTAssertTrue(scene.waitForExistence(timeout: 5))
        scene.tap()
        app.buttons["show-me"].tap()
        XCTAssertTrue(any("menu-detail").waitForExistence(timeout: 5), "home is the game's menu with a panel open")
        // The strip was opened above to reach Find my spot; with progress it folds away again.
        closeExtras()
        XCTAssertEqual(app.buttons["menu-extras"].value as? String, "Closed")
        snap("\(number)-look-\(look)-main")
        app.buttons["log-tab-quests"].tap()
        XCTAssertTrue(any("log-region-dunes").waitForExistence(timeout: 5), "the log goes region by region")
        let goat = app.buttons["log-q-dunes-lost-goat"]
        XCTAssertTrue(goat.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["menu-ask"].exists, "the hint bar along the bottom asks about the picked quest")
        snap(log)
        goat.openRow()
        XCTAssertTrue(goat.isSelected)
        XCTAssertTrue(app.buttons["menu-open"].waitForExistence(timeout: 5))
        snap("\(number + 1)-look-\(look)-quests")
        goat.tap()
        XCTAssertTrue(app.buttons["menu-open"].waitForNonExistence(timeout: 5), "a second tap on the open quest closes it")
        XCTAssertTrue(goat.isSelected, "closed, the quest stays picked")
        goat.tap()
        XCTAssertTrue(app.buttons["menu-open"].waitForExistence(timeout: 5), "a third tap opens it again")
        app.buttons["log-tab-world"].tap()
        XCTAssertTrue(app.buttons["log-tab-world"].isSelected)
        snap("\(number + 2)-look-\(look)-world")
        app.terminate()
    }

    func testRebirthLook() throws { chapterLook("rebirth", number: 37, log: "55-rebirth-log") }
    func testRedDeadLook() throws { chapterLook("rdr2", number: 40, log: "56-rdr2-log") }


    /// The chapter switch in Rebirth's look: placed in chapter 2, it lists the chapters (later ones by number
    /// only); going back to chapter 1 offers a replay, then loading chapter 2 shows when each quest can be done.
    func testChapterSwitchAndReplayTiming() throws {
        app.launchArguments = ["-uiTest", "-chapterDemo", "-demoLook", "rebirth"]
        app.launch()
        if app.buttons["back-to-shelf"].waitForExistence(timeout: 3) { app.buttons["back-to-shelf"].tap() }
        XCTAssertTrue(app.buttons["open-guide"].waitForExistence(timeout: 10))
        app.buttons["open-guide"].tap()
        XCTAssertTrue(app.staticTexts["pack-title"].waitForExistence(timeout: 5))
        openExtras()
        if app.buttons["First playthrough"].exists { app.buttons["First playthrough"].tap() }
        app.buttons["find-my-spot"].tap()
        app.buttons["chapter-2"].tap()
        XCTAssertTrue(app.buttons["scene-c2-2"].waitForExistence(timeout: 5))
        app.buttons["scene-c2-2"].tap()
        app.buttons["show-me"].tap()
        let opener = app.buttons["open-chapter-switch"]
        XCTAssertTrue(opener.waitForExistence(timeout: 5), "the chapter chip opens the chapter switch")
        opener.tap()
        XCTAssertTrue(any("chapter-switch").waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["chapter-row-2"].isSelected, "the chapter he's in is marked")
        XCTAssertTrue(app.buttons["part-row-2"].isSelected, "the main story part he's on is marked")
        XCTAssertTrue(app.buttons["part-row-3"].exists, "the chapter's other parts are listed")
        snap("48-chapter-switch")
        app.buttons["chapter-row-1"].tap()
        let replayOne = app.buttons["replay-chapter-1"]
        XCTAssertTrue(replayOne.waitForExistence(timeout: 5), "going back offers a replay")
        replayOne.tap()
        XCTAssertTrue(opener.waitForExistence(timeout: 5))
        opener.tap()
        let rowTwo = app.buttons["chapter-row-2"]
        XCTAssertTrue(rowTwo.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["back-to-first-run"].exists, "a replay can switch back to the first playthrough")
        rowTwo.tap()
        let quests = app.buttons["log-tab-quests"]
        XCTAssertTrue(quests.waitForExistence(timeout: 5))
        quests.tap()
        XCTAssertTrue(any("log-region-dunes").waitForExistence(timeout: 5), "the log opens on the loaded chapter's region")
        app.buttons["log-region-prev"].tap()
        let kite = app.buttons["log-q-harbor-kite"]
        XCTAssertTrue(kite.waitForExistence(timeout: 5))
        XCTAssertTrue(kite.label.contains("Last chance") || any("timing-tag").firstMatch.exists, "closing quests say so")
        XCTAssertTrue(app.buttons["log-q-harbor-lanterns"].exists, "what closed earlier shows as gone")
        let headings = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'timing-group-'"))
        XCTAssertGreaterThan(headings.count, 1, "a replay's list is split by when each quest can be done")
        snap("49-replay-timing")
        // The replay starts at the chapter's first part; moving to its last part keeps side quests in step.
        XCTAssertEqual(app.staticTexts["part-label"].firstMatch.label, "Part 1 of 3")
        opener.tap()
        let partThree = app.buttons["part-row-3"]
        XCTAssertTrue(partThree.waitForExistence(timeout: 5))
        snap("50-replay-parts")
        partThree.tap()
        XCTAssertTrue(opener.waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["part-label"].firstMatch.label, "Part 3 of 3")
        // The chapter card opens the chapter's main story: its parts, his own picked, earlier chapters done
        // and folded, later ones folded; Done on his part moves him on.
        let card = app.buttons["chapter-card"]
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        card.tap()
        let two = app.buttons["group-story-ch2"]
        XCTAssertTrue(two.waitForExistence(timeout: 5))
        XCTAssertEqual(two.value as? String, "Open", "the chapter he's replaying is open")
        XCTAssertEqual(app.buttons["group-story-ch1"].value as? String, "Folded")
        XCTAssertEqual(app.buttons["group-story-ch3"].value as? String, "Folded", "chapters ahead start folded")
        XCTAssertTrue(app.buttons["log-c2-3"].isSelected, "the cursor is on the part he's on")
        XCTAssertTrue(app.buttons["log-c2-2"].exists, "the chapter's other parts are listed to tap through")
        let next = app.buttons["done-next"]
        XCTAssertTrue(next.waitForExistence(timeout: 5), "his part's panel moves him on")
        snap("59-replay-chapter-story")
        next.tap()
        XCTAssertTrue(app.buttons["group-story-ch3"].waitForExistence(timeout: 5))
        let three = app.buttons["log-c3-1"]
        XCTAssertTrue(three.waitForExistence(timeout: 5), "the next part is chapter 3's first")
        XCTAssertTrue(three.isSelected)
        app.terminate()
    }

    /// Finished chapters fold away in the story log: placed in chapter 2, chapter 1 starts folded,
    /// a tap on its heading opens it and another folds it again.
    func testFinishedChapterFolds() throws {
        app.launchArguments = ["-uiTest", "-chapterDemo", "-demoLook", "rdr2"]
        app.launch()
        if app.buttons["back-to-shelf"].waitForExistence(timeout: 3) { app.buttons["back-to-shelf"].tap() }
        XCTAssertTrue(app.buttons["open-guide"].waitForExistence(timeout: 10))
        app.buttons["open-guide"].tap()
        XCTAssertTrue(app.staticTexts["pack-title"].waitForExistence(timeout: 5))
        openExtras()
        if app.buttons["First playthrough"].exists { app.buttons["First playthrough"].tap() }
        app.buttons["find-my-spot"].tap()
        app.buttons["chapter-2"].tap()
        XCTAssertTrue(app.buttons["scene-c2-2"].waitForExistence(timeout: 5))
        app.buttons["scene-c2-2"].tap()
        app.buttons["show-me"].tap()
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

    /// A boss page dressed in Lightning Returns' and Red Dead's looks, so full pages match the menus.
    func testBossPageInEachLook() throws {
        for (look, shot) in [("lr", "46-look-lr-boss"), ("rdr2", "47-look-rdr2-boss")] {
            app.terminate()
            app.launchArguments = ["-uiTest", "-seedDemoProgress", "-demoLook", look]
            app.launch()
            XCTAssertTrue(app.staticTexts["pack-title"].waitForExistence(timeout: 10))
            openExtras()
            app.buttons["bosses-and-builds"].tap()
            XCTAssertTrue(app.buttons["guide-g-reed-snapper"].waitForExistence(timeout: 5))
            app.buttons["guide-g-reed-snapper"].tap()
            XCTAssertTrue(app.staticTexts["guide-title"].waitForExistence(timeout: 5))
            snap(shot)
        }
    }
}
