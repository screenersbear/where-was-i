import XCTest
@testable import WhereCore

/// Placing him from a quest name on his game screen, and answers about one quest's page.
final class PlaceTests: XCTestCase {
    let pack = try! Pack.load(from: ConformanceTests.repo.appendingPathComponent("Packs/demo/pack.json"))
    var engine: Engine { Engine(pack: pack) }

    func testQuestOnScreenPlacesStoryBehindIt() {
        // The Island Bell needs the Reed Flute, which needs the Ferryman's Bell done.
        let a = engine.place("q-island-bell", finished: false, into: SpotAnswers(day: 1))
        let spot = engine.findSpot(a)
        XCTAssertTrue(spot.done.contains("river-1"))
        XCTAssertTrue(spot.done.contains("town-0"))
        XCTAssertEqual(spot.active, ["river-2"])
    }

    /// The chapter demo told by its worlds, as a game without chapters or a quest log is; the last stretch
    /// goes back to the first world.
    private var worlds: Pack {
        var p = try! Pack.load(from: ConformanceTests.repo.appendingPathComponent("Packs/demo-chapters/pack.json"))
        p.story = StoryWords(unit: "world", ask: "Which world are you in?", typeField: "Place or boss", typeHelp: "Type it.")
        p.features = ["linear"]
        let names = ["The Harbor", "The Dunes", "At Sea", "The Harbor (second visit)"]
        for i in p.chapters!.indices { p.chapters![i].label = names[i]; p.chapters![i].title = names[i] }
        p.chapters![3].area = "harbor"
        for i in p.steps.indices where p.steps[i].chapter == 4 { p.steps[i].area = "harbor" }
        return p
    }

    func testWorldsAndTheirVisits() {
        let e = Engine(pack: worlds)
        XCTAssertEqual(e.storyWorlds().map(\.id), ["harbor", "dunes", "other"])
        XCTAssertEqual(e.visits(to: "harbor").map(\.id), [1, 4])
        XCTAssertEqual(e.visits(to: "harbor").last?.steps.map(\.id), ["c4-1", "c4-2"])
        XCTAssertEqual(e.visits(to: "isle").count, 0)
    }

    func testSpotOnAPartCountsEverythingBeforeIt() {
        let p = worlds, e = Engine(pack: p)
        let on = e.findSpot(e.spot(on: p.step("c2-2")))
        XCTAssertEqual(on.active, ["c2-2"])
        XCTAssertEqual(on.done, ["c1-1", "c1-2", "c2-1"])
        let next = e.partAfter(p.step("c2-3")!)
        XCTAssertEqual(next?.id, "c3-1", "finishing a visit moves on to the next world")
        XCTAssertNil(e.partAfter(p.step("c4-2")!))
        XCTAssertEqual(e.findSpot(e.spot(on: nil)).done.count, p.steps.count, "after the last part it's all done")
    }

    func testTypingAPlaceOrBossFindsTheStory() {
        let p = worlds
        XCTAssertEqual(Search.names("sand wyrm", in: p).map(\.id), ["c2-2"])
        XCTAssertEqual(Search.names("harbor", in: p).first?.id, "c1-1", "the first visit comes first")
        XCTAssertFalse(Search.names("nets", in: p).contains { $0.kind == .quest }, "only the story places him")
    }

    func testNothingSaysChapterInAGameWithoutThem() {
        let p = worlds, e = Engine(pack: p)
        XCTAssertEqual(p.chapterHeading(4), "The Harbor (second visit)")
        for step in p.steps {
            let progress = GameProgress(done: Set(p.steps.filter { $0.order < step.order }.map(\.id)), active: [step.id])
            for q in p.quests {
                let said = [e.timing(q, progress)?.text, e.lockReason(q, progress).map(e.describe), e.replayHint(q)].compactMap { $0 }
                for s in said { XCTAssertFalse(s.lowercased().contains("chapter"), s) }
            }
        }
    }

    func testQuestsBeforeAreFound() {
        XCTAssertEqual(engine.questsBefore("q-island-bell"), ["q-reed-flute"])
    }

    func testStartedQuestsSurviveReplaySwitch() {
        let story = Set(pack.steps.map(\.id))
        var p = GameProgress(done: ["river-1"], active: ["river-2", "q-reed-flute"])
        p.startReplay(storySteps: story)
        XCTAssertEqual(p.active, ["q-reed-flute"])
        p.active.insert("q-kite")
        p.endReplay(storySteps: story)
        XCTAssertEqual(p.active, ["river-2", "q-reed-flute", "q-kite"])
    }

    func testChecklistBoxesTickOneAtATimeAndEachPlaythroughKeepsItsOwn() {
        let story = Set(pack.steps.map(\.id))
        var p = GameProgress(active: ["river-2"])
        p.toggleTick("river-2", 1)
        XCTAssertEqual(p.ticked("river-2"), [1])
        p.toggleTick("river-2", 0)
        p.toggleTick("river-2", 1)
        XCTAssertEqual(p.ticked("river-2"), [0])
        p.startReplay(storySteps: story)
        XCTAssertEqual(p.ticked("river-2"), [], "a replay starts with clear boxes")
        p.toggleTick("river-2", 1)
        p.endReplay(storySteps: story)
        XCTAssertEqual(p.ticked("river-2"), [0], "back on the first run its own ticks are there")
        p.startReplay(storySteps: story)
        XCTAssertEqual(p.ticked("river-2"), [], "a new replay doesn't keep the last one's ticks")
    }

    func testFinishedStepMovesToTheNextOne() {
        let a = engine.place("river-2", finished: true, into: SpotAnswers(day: 1))
        XCTAssertEqual(a.chains["river"]?.pick, "river-3")
        let last = engine.place("river-3", finished: true, into: a)
        XCTAssertEqual(last.chains["river"]?.status, "done")
    }

    func testOnlyMovesForward() {
        let ahead = engine.place("river-3", finished: false, into: SpotAnswers(day: 1))
        let back = engine.place("river-1", finished: false, into: ahead)
        XCTAssertEqual(back.chains["river"]?.pick, "river-3")
    }

    func testPiecesAreTicked() {
        let a = engine.place("lantern-a", finished: true, into: SpotAnswers(day: 1))
        XCTAssertEqual(a.chains["lanterns"]?.pieces, ["lantern-a"])
        XCTAssertEqual(a.chains["lanterns"]?.status, "started")
    }

    func testTypedNameFindsTheQuest() {
        XCTAssertEqual(Search.names("reed flute", in: pack).first?.id, "q-reed-flute")
    }

    func testNamesAreTitlesOnly() {
        let titles = Search.names("Island Bell", in: pack).map(\.title)
        XCTAssertEqual(titles, ["The Island Bell"])
    }

    func testAnswerWordsAreWhole() {
        let q = pack.quest("q-reed-flute")!
        XCTAssertFalse(Search.answer("what's the mission", about: q.id, in: pack).contains("close for good"))
        XCTAssertTrue(Search.answer("can\u{2019}t start it", about: q.id, in: pack).contains("opens")
                      || Search.answer("can\u{2019}t start it", about: q.id, in: pack).contains("waits on"))
    }

    func testQuestAnswerUsesItsOwnPage() {
        let q = pack.quest("q-reed-flute")!
        let answer = Search.answer("Where is it?", about: q.id, in: pack)
        XCTAssertTrue(answer.contains(pack.area(q.area)?.name ?? q.area))
        XCTAssertFalse(Search.answer("how do I do it", about: q.id, in: pack).isEmpty)
    }
}
