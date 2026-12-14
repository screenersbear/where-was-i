import XCTest

/// The quest map on the made-up demo book, in the plain look and each game's look: open it, pick a mark,
/// and reach it from a quest with Show on map.
final class MapUITests: XCTestCase {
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

    /// Opens the map from home, checks the marks follow the log, picks the reed flute and snaps it.
    private func openMapAndPick(look: String?, shot: String) {
        app.terminate()
        app.launchArguments = ["-uiTest", "-seedDemoProgress"] + (look.map { ["-demoLook", $0] } ?? [])
        app.launch()
        XCTAssertTrue(app.staticTexts["pack-title"].waitForExistence(timeout: 10))
        // Rebirth keeps its map as a tab beside Story and Quests, like the game; the others list it with the pages,
        // which a game's look folds into the strip under its header.
        if look == "lr" || look == "rdr2" { openExtras() }
        let open = app.buttons[look == "rebirth" ? "log-tab-map" : "open-map"]
        XCTAssertTrue(open.waitForExistence(timeout: 5), "the menu has a Map item when the pack has maps")
        open.tap()
        XCTAssertTrue(any("quest-map").waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["pin-river-2"].waitForExistence(timeout: 5), "opens on the region he's in")
        XCTAssertFalse(app.buttons["pin-river-3"].exists, "a story step further on stays off the map")
        let flute = app.buttons["pin-q-reed-flute"]
        XCTAssertTrue(flute.exists)
        // Rebirth's map fills the whole screen, so it opens closer in: step back once if the mark is off the edge.
        if look == "rebirth" && !flute.isHittable { app.buttons["map-zoom-out"].tap() }
        flute.tap()
        XCTAssertTrue(flute.isSelected, "the picked mark shows as picked")
        XCTAssertTrue(any("map-panel").exists)
        XCTAssertTrue(app.buttons["map-open-quest"].isEnabled)
        XCTAssertTrue(app.buttons["map-ask"].isEnabled)
        snap(shot)
    }

    func testMapPlain() throws {
        openMapAndPick(look: nil, shot: "50-map-plain")
        // Open quest, then back to the map with Show on map: it opens with that quest picked.
        app.buttons["map-open-quest"].tap()
        let show = app.buttons["show-on-map"]
        XCTAssertTrue(show.waitForExistence(timeout: 5), "a pinned quest's page offers Show on map")
        show.tap()
        XCTAssertTrue(app.buttons["pin-q-reed-flute"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["pin-q-reed-flute"].isSelected)
    }

    func testMapLightningReturns() throws {
        openMapAndPick(look: "lr", shot: "51-map-lr")
        XCTAssertTrue(any("map-day").exists, "the map's header shows the day and days left, as the log's top row does")
        // From the quest menu's panel: Show on map picks that quest.
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["log-tab-side"].tap()
        let flute = app.buttons["log-q-reed-flute"]
        XCTAssertTrue(flute.waitForExistence(timeout: 5))
        flute.openRow()
        let show = app.buttons["show-on-map"]
        XCTAssertTrue(show.waitForExistence(timeout: 5), "the quest's panel offers Show on map")
        show.tap()
        XCTAssertTrue(app.buttons["pin-q-reed-flute"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["pin-q-reed-flute"].isSelected)
        snap("54-map-show-on-map-lr")
    }

    func testMapRebirth() throws {
        openMapAndPick(look: "rebirth", shot: "52-map-rebirth")
        // As in the game, the map runs edge to edge, on under the region's band and the panel, with the legend on it.
        let canvas = any("map-canvas").firstMatch.frame, window = app.windows.firstMatch.frame
        XCTAssertEqual(canvas.minX, window.minX, accuracy: 1)
        XCTAssertEqual(canvas.width, window.width, accuracy: 1)
        XCTAssertGreaterThanOrEqual(canvas.maxY, any("map-panel").firstMatch.frame.maxY, "the map runs on under the panel")
        XCTAssertLessThanOrEqual(canvas.minY, app.buttons["map-region"].frame.minY, "and under the region's band")
        let legend = any("map-legend").firstMatch.frame
        XCTAssertTrue(canvas.contains(legend), "the legend sits on the map")
        XCTAssertLessThan(legend.midY, canvas.midY, "at its top")
        XCTAssertTrue(app.buttons["map-zoom-in"].isHittable)
        // As on the board: the tab strip at the very top, the way back under it.
        let back = app.buttons["map-back"]
        XCTAssertTrue(back.exists)
        XCTAssertLessThanOrEqual(app.buttons["map-tab-map"].frame.maxY, back.frame.minY + 1, "the tab strip sits above the way back")
        // The river map comes in two parts.
        let part = app.buttons["map-part-river-2"]
        XCTAssertTrue(part.exists)
        part.tap()
        XCTAssertTrue(part.isSelected)
        XCTAssertTrue(app.buttons["pin-river-2"].waitForNonExistence(timeout: 5))
    }

    func testMapRedDead() throws {
        openMapAndPick(look: "rdr2", shot: "53-map-rdr2")
        let waypoint = app.buttons["map-waypoint"]
        XCTAssertTrue(waypoint.exists)
        waypoint.tap()
        XCTAssertEqual(app.buttons["map-waypoint"].label, "Clear waypoint", "Set waypoint is a real button")
    }

    /// The market stalls in Ember Town sit almost on one spot: they show as one mark with a count. Tapping it
    /// zooms in centred on it, and once it's as close as the map goes, the panel lists them to pick one.
    func testMapCluster() throws {
        app.launchArguments = ["-uiTest", "-seedDemoProgress"]
        app.launch()
        XCTAssertTrue(app.staticTexts["pack-title"].waitForExistence(timeout: 10))
        app.buttons["open-map"].tap()
        XCTAssertTrue(any("quest-map").waitForExistence(timeout: 5))
        // Over to Ember Town.
        app.buttons["map-region"].tap()
        let town = app.buttons["map-region-town"]
        if town.waitForExistence(timeout: 3) { town.tap() } else { app.buttons["Ember Town"].firstMatch.tap() }
        let cluster = app.buttons["map-cluster-0"]
        XCTAssertTrue(cluster.waitForExistence(timeout: 5), "marks on top of each other show as one mark")
        XCTAssertTrue(cluster.label.contains("quests here"), cluster.label)
        XCTAssertFalse(app.buttons["pin-q-spice-stall"].exists, "a crowded mark sits inside the group")
        XCTAssertTrue(app.buttons["pin-q-lost-cat"].exists, "a mark with room around it stays on its own")
        XCTAssertTrue(cluster.isHittable, "the count sits beside its marks, inside the map")
        snap("60-map-cluster")
        // Each tap zooms in on it, until the map is as close as it goes and the panel lists them.
        let list = any("map-crowd")
        for _ in 0..<4 where !list.exists {
            app.buttons["map-cluster-0"].tap()
            _ = list.waitForExistence(timeout: 2)
        }
        XCTAssertTrue(list.exists, "at the closest zoom the crowded marks are listed under the map")
        let stall = app.buttons["map-crowd-q-spice-stall"]
        XCTAssertTrue(stall.exists)
        snap("61-map-cluster-list")
        stall.tap()
        let pin = app.buttons["pin-q-spice-stall"]
        XCTAssertTrue(pin.waitForExistence(timeout: 5), "the picked mark always shows on its own")
        XCTAssertTrue(pin.isSelected)
        XCTAssertFalse(list.exists)
        XCTAssertTrue(app.buttons["map-open-quest"].isEnabled)
    }
}
