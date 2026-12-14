import XCTest
@testable import WhereCore

/// The game's own log, rebuilt: only what he has found, with the answers the game leaves out.
final class LogTests: XCTestCase {
    let pack = try! Pack.load(from: ConformanceTests.repo.appendingPathComponent("Packs/demo/pack.json"))
    let chapters = try! Pack.load(from: ConformanceTests.repo.appendingPathComponent("Packs/demo-chapters/pack.json"))
    var engine: Engine { Engine(pack: pack) }
    var storyTab: LogTab { pack.logLayout.tabs.first { $0.show.contains("story") }! }

    func testStoryShowsOnlyWhatHeHasReached() {
        let p = GameProgress(day: 2, done: ["town-0", "river-1"], active: ["river-2"])
        let groups = engine.log(storyTab, p)
        let ids = groups.flatMap(\.entries).map(\.id)
        XCTAssertTrue(ids.contains("river-1"))
        XCTAssertTrue(ids.contains("river-2"))
        XCTAssertFalse(ids.contains("river-3"), "a step further on must not be named")
        let river = groups.first { $0.entries.contains { $0.id == "river-2" } }!
        XCTAssertEqual(river.hidden, 1)
        XCTAssertEqual(river.entries.first { $0.id == "river-2" }?.state, .started)
        XCTAssertNotNil(river.entries.first { $0.id == "river-2" }?.next)
    }

    func testStepWithNoChainStillShows() {
        let p = GameProgress(day: 1, done: ["town-0"], active: [])
        XCTAssertTrue(engine.log(storyTab, p).flatMap(\.entries).contains { $0.id == "town-0" })
    }

    func testReplayShowsEverything() {
        var p = GameProgress(day: 1, done: [], active: [])
        p.mode = "replay"
        XCTAssertEqual(engine.log(storyTab, p).flatMap(\.entries).count, pack.steps.count)
    }

    func testQuestStatesAndMissable() {
        let side = pack.logLayout.tabs.first { $0.show.contains("side") }!
        var p = GameProgress(day: 2, done: ["town-0", "river-1"], active: ["q-reed-flute"])
        p.done.insert("q-lost-cat")
        let entries = engine.log(side, p).flatMap(\.entries)
        XCTAssertEqual(entries.first { $0.id == "q-reed-flute" }?.state, .started)
        XCTAssertEqual(entries.first { $0.id == "q-lost-cat" }?.state, .done)
        XCTAssertEqual(entries.first { $0.id == "q-island-bell" }?.state, .later)
        XCTAssertNotNil(entries.first { $0.id == "q-island-bell" }?.needs)
        XCTAssertEqual(entries.first { $0.id == "q-kite" }?.missable, "Gone after Day 3")
    }

    func testQuestPastItsLastDayShowsAsGone() {
        let side = pack.logLayout.tabs.first { $0.show.contains("side") }!
        let p = GameProgress(day: 5, done: ["town-0"], active: [])
        let kite = engine.log(side, p).flatMap(\.entries).first { $0.id == "q-kite" }
        XCTAssertEqual(kite?.state, .later)
        XCTAssertEqual(kite?.timing, .gone("Ended after Day 3"))
    }

    func testStartedGathersEveryTab() {
        let p = GameProgress(day: 2, done: ["town-0", "river-1"], active: ["river-2", "q-reed-flute"])
        XCTAssertEqual(Set(engine.logStarted(p).map(\.id)), ["river-2", "q-reed-flute"])
    }

    func testLaterQuestNeverNamesAStoryStepHeHasntReached() {
        let side = pack.logLayout.tabs.first { $0.show.contains("side") }!
        let fresh = engine.log(side, GameProgress(day: 1, done: [], active: [])).flatMap(\.entries)
        XCTAssertEqual(fresh.first { $0.id == "q-reed-flute" }?.needs, "Later in the main story")
        let further = engine.log(side, GameProgress(day: 1, done: ["town-0"], active: [])).flatMap(\.entries)
        XCTAssertEqual(further.first { $0.id == "q-reed-flute" }?.needs, "After The Ferryman's Bell")
    }

    func testChapterGameListsOnlyWhatHeHasReached() {
        let e = Engine(pack: chapters)
        let tab = chapters.logLayout.tabs.first { $0.show.contains("side") }!
        let fresh = GameProgress(day: 1, done: [], active: [])
        let ids = e.log(tab, fresh).flatMap(\.entries).map(\.id)
        XCTAssertFalse(ids.contains("q-isle-keeper"), "a quest from a later chapter stays out of a first run")
        var replay = fresh
        replay.mode = "replay"
        XCTAssertTrue(e.log(tab, replay).flatMap(\.entries).map(\.id).contains("q-isle-keeper"))
    }

    func testNextFollowsTheChainHeIsIn() {
        // River 3 only opens at night; at noon the Hills are open. He's mid-river, so the river comes first.
        var p = GameProgress(day: 2, done: ["town-0", "river-1", "river-2"], active: [])
        p.time = "12:00"
        XCTAssertEqual(engine.nextUp(p).first?.id, "river-3")
        XCTAssertTrue(engine.otherStarts(p).isEmpty, "no choice of areas while one is under way")
    }

    func testFinishedAreaOffersTheOthers() {
        var p = GameProgress(day: 3, done: ["town-0", "river-1", "river-2", "river-3"], active: [])
        p.time = "12:00"
        let first = engine.nextUp(p).first
        let others = engine.otherStarts(p)
        XCTAssertNotNil(first)
        XCTAssertFalse(others.contains { $0.chain == first?.chain })
        XCTAssertEqual(Set(([first!] + others).compactMap(\.chain)), ["hills", "lanterns"])
    }

    func testRegionKeepsOneRegion() {
        let e = Engine(pack: chapters)
        let tab = chapters.logLayout.tabs.first { !$0.show.contains("story") }!
        let area = chapters.areas[0].id
        let groups = e.log(tab, GameProgress(day: 1, done: [], active: []), region: area)
        XCTAssertTrue(groups.allSatisfy { $0.id.hasSuffix(area) })
        XCTAssertEqual(chapters.logLayout.regions, true)
    }

    func testFinishedChapterFoldsAndTheOneHesInDoesNot() {
        let e = Engine(pack: chapters)
        let tab = chapters.logLayout.tabs.first { $0.show.contains("story") }!
        let groups = e.log(tab, GameProgress(day: 1, done: ["c1-1", "c1-2"], active: ["c2-1"]))
        XCTAssertEqual(groups.first { $0.id == "story-ch1" }?.finished, true, "every step of chapter 1 is done")
        XCTAssertEqual(groups.first { $0.id == "story-ch2" }?.finished, false, "chapter 2 is under way")
        let half = e.log(tab, GameProgress(day: 1, done: ["c1-1"], active: ["c1-2"]))
        XCTAssertEqual(half.first { $0.id == "story-ch1" }?.finished, false)
    }

    func testReplayStoryTracksItsOwnPlace() {
        let e = Engine(pack: chapters)
        let tab = chapters.logLayout.tabs.first { $0.show.contains("story") }!
        var p = GameProgress(day: 1, done: [], active: [])
        p.startReplay(storySteps: Set(chapters.steps.map(\.id)))
        p.replayChapter = 2
        p.replayStep = "c2-2"
        let groups = e.log(tab, p)
        let state = { (id: String) in groups.flatMap(\.entries).first { $0.id == id }?.state }
        XCTAssertEqual(state("c1-2"), .done)
        XCTAssertEqual(state("c2-1"), .done)
        XCTAssertEqual(state("c2-2"), .started, "the part he loaded is the one he's on")
        XCTAssertEqual(state("c2-3"), .later, "a replay's later parts aren't done, whatever the first run did")
        XCTAssertEqual(state("c4-2"), .later)
        XCTAssertEqual(groups.first { $0.id == "story-ch2" }?.startsFolded, false, "his chapter starts open")
        XCTAssertEqual(groups.first { $0.id == "story-ch1" }?.startsFolded, true)
        XCTAssertEqual(groups.first { $0.id == "story-ch3" }?.startsFolded, true, "chapters ahead start folded")
        XCTAssertEqual(e.partAfter("c2-3"), "c3-1", "the last part of a chapter leads into the next")
        XCTAssertEqual(chapters.logNumber("c2-1"), 1, "a story card's number is its part, as Part 1 of 3 says")
        XCTAssertEqual(chapters.logNumber("c2-3"), 3)
        p.replayChapter = nil
        XCTAssertTrue(e.log(tab, p).flatMap(\.entries).allSatisfy { $0.state == .done }, "after the credits it's all done")
    }
}
