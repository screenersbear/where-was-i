import XCTest
@testable import WhereCore

/// When each quest can be done, from where he is in the story: on a first run and on a replay,
/// in chapter games (regions that close and come back) and in day games.
final class TimingTests: XCTestCase {
    let days = try! Pack.load(from: ConformanceTests.repo.appendingPathComponent("Packs/demo/pack.json"))
    let chapters = try! Pack.load(from: ConformanceTests.repo.appendingPathComponent("Packs/demo-chapters/pack.json"))

    private func replay(_ chapter: Int?) -> GameProgress {
        var p = GameProgress(day: 1, done: Set(chapters.steps.map(\.id)), active: [])
        p.mode = "replay"
        p.replayChapter = chapter
        return p
    }

    private func t(_ id: String, _ p: GameProgress, in pack: Pack? = nil) -> QuestTiming? {
        let pack = pack ?? chapters
        return Engine(pack: pack).timing(pack.quest(id)!, p)
    }

    func testReplayChapterTwo() {
        let p = replay(2)
        XCTAssertEqual(t("q-harbor-kite", p), .closing("Last chance: gone after Chapter 2"))
        XCTAssertEqual(t("q-harbor-nets", p), .pausing("Region closes after this chapter · back in Chapter 4"))
        XCTAssertEqual(t("q-harbor-lanterns", p), .gone("Gone after Chapter 1"))
        XCTAssertEqual(t("w-ferry-cards", p), .opensLater("Opens in Chapter 3"))
        XCTAssertEqual(t("q-isle-keeper", p), .opensLater("Opens in Chapter 4"))
    }

    func testRegionShutThenBack() {
        let three = replay(3)
        XCTAssertEqual(t("q-harbor-nets", three), .opensLater("Back in Chapter 4"))
        XCTAssertEqual(t("w-ferry-cards", three), .closing("Last chance: gone after Chapter 3"))
        let four = replay(4)
        XCTAssertEqual(t("q-harbor-nets", four), .openNow)
        XCTAssertEqual(t("w-ferry-cards", four), .gone("Gone after Chapter 3"))
    }

    func testAfterTheCredits() {
        let p = replay(nil)
        XCTAssertEqual(t("q-harbor-nets", p), .openNow)
        XCTAssertEqual(t("w-ferry-cards", p), .gone("Gone after Chapter 3 · load it with Chapter Select"))
    }

    func testFirstRunGoneOffersChapterSelect() {
        let p = GameProgress(day: 1, done: ["c1-1", "c1-2", "c2-1"], active: ["c2-2"])
        XCTAssertEqual(t("q-harbor-lanterns", p), .gone("Gone after Chapter 1 · replay it with Chapter Select"))
        XCTAssertEqual(t("q-harbor-kite", p), .closing("Last chance: gone after Chapter 2"))
        XCTAssertNil(t("q-harbor-kite", GameProgress(day: 1, done: ["q-harbor-kite"], active: [])), "done: nothing to say")
    }

    func testReplayLocksWhatTheLoadedChapterCantReach() {
        let e = Engine(pack: chapters)
        XCTAssertEqual(e.lockReason(chapters.quest("q-harbor-nets")!, replay(3)), .notOpenIn(3))
        XCTAssertNil(e.lockReason(chapters.quest("q-harbor-nets")!, replay(nil)), "after the credits everything is open")
    }

    func testReplayLogOrder() {
        let e = Engine(pack: chapters)
        let tab = chapters.logLayout.tabs.first { $0.show.contains("side") }!
        let dunes = e.log(tab, replay(2), region: "dunes").flatMap(\.entries)
        XCTAssertEqual(dunes.map(\.id), ["q-dunes-lost-goat", "q-dunes-race"], "paused before locked")
        let harbor = e.log(tab, replay(2), region: "harbor").flatMap(\.entries)
        XCTAssertEqual(harbor.map(\.id), ["q-harbor-kite", "q-harbor-nets", "q-harbor-lanterns"], "closing first, gone last")
        XCTAssertEqual(harbor.first?.timing, .closing("Last chance: gone after Chapter 2"))
    }

    func testFirstRunStillHidesChaptersAhead() {
        let e = Engine(pack: chapters)
        let tab = chapters.logLayout.tabs.first { $0.show.contains("side") }!
        let p = GameProgress(day: 1, done: ["c1-1", "c1-2", "c2-1"], active: ["c2-2"])
        let ids = e.log(tab, p).flatMap(\.entries).map(\.id)
        XCTAssertFalse(ids.contains("q-isle-keeper"))
        XCTAssertTrue(ids.contains("q-harbor-lanterns"), "what he missed shows, marked gone")
    }

    func testCounts() {
        let e = Engine(pack: chapters)
        let fresh = e.timingCounts(GameProgress(day: 1, done: [], active: []), area: nil)
        XCTAssertEqual(fresh.open, 1)
        XCTAssertEqual(fresh.closing, 1)
        XCTAssertEqual(fresh.later, 0, "a first run doesn't count chapters ahead")
        let two = e.timingCounts(replay(2), area: nil)
        XCTAssertEqual(two.open, 4)
        XCTAssertEqual(two.closing, 1)
        XCTAssertEqual(two.later, 2)
    }

    func testLastChapterFromUntilText() {
        var pack = chapters
        pack.chapters![3].label = "Epilogue Part 1"
        let e = Engine(pack: pack)
        var q = pack.quest("q-isle-keeper")!
        q.until = "End of Chapter 3 (before the ferry)"
        XCTAssertEqual(e.lastChapter(q), 3)
        q.until = "Before the epilogue"
        XCTAssertEqual(e.lastChapter(q), 3)
        q.closesAfter = 2
        XCTAssertEqual(e.lastChapter(q), 2, "closesAfter wins")
        q.closesAfter = nil
        q.until = "Leaving the isle"
        XCTAssertNil(e.lastChapter(q))
    }

    func testDayWindows() {
        XCTAssertEqual(t("q-kite", GameProgress(day: 1), in: days), .openNow)
        XCTAssertEqual(t("q-kite", GameProgress(day: 2), in: days), .closing("Gone after Day 3, tomorrow"))
        XCTAssertEqual(t("q-kite", GameProgress(day: 3), in: days), .closing("Last day: gone after Day 3"))
        XCTAssertEqual(t("q-kite", GameProgress(day: 4), in: days), .gone("Ended after Day 3"))
        XCTAssertEqual(t("q-night-market", GameProgress(day: 1), in: days), .opensLater("From Day 2"))
        XCTAssertEqual(t("q-lost-cat", GameProgress(day: 1), in: days), .openNow)
    }
}
