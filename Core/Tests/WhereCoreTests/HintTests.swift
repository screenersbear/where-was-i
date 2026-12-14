import XCTest
@testable import WhereCore

/// Don't-miss hints: hidden until he gets there, gone once too late, done with their quest, and answerable by Ask.
final class HintTests: XCTestCase {
    let pack = try! Pack.load(from: ConformanceTests.repo.appendingPathComponent("Packs/demo/pack.json"))
    var engine: Engine { Engine(pack: pack) }
    var onRiver: GameProgress { GameProgress(day: 2, done: ["town-0", "river-1"], active: ["river-2"]) }

    func testHintsWaitUntilHeGetsThere() {
        let ids = engine.hints(onRiver).map(\.id)
        XCTAssertTrue(ids.contains("hint-demo-weir"), "its step is the one he's on")
        XCTAssertFalse(ids.contains("hint-demo-crow"), "the tower is further on")
        XCTAssertTrue(engine.hiddenGuides(onRiver).contains("hint-demo-crow"))
    }

    func testWhatCanBeLostComesFirst() {
        XCTAssertEqual(engine.hints(onRiver).first?.kind, "missable")
    }

    func testAreaFilter() {
        let river = engine.hints(onRiver, area: "river").map(\.id)
        XCTAssertTrue(river.contains("hint-demo-weir"))
        XCTAssertFalse(river.contains("hint-demo-kite"))
    }

    func testPastItsDayItIsGone() {
        var late = onRiver
        late.day = 5
        let kite = pack.hint("hint-demo-kite")!
        XCTAssertEqual(engine.state(kite, late), .gone)
        XCTAssertFalse(engine.hints(late).contains { $0.id == kite.id })
        XCTAssertTrue(engine.hints(late, all: true).contains { $0.id == kite.id })
    }

    func testDoneWithItsQuest() {
        var p = onRiver
        p.done.insert("q-reed-flute")
        XCTAssertEqual(engine.state(pack.hint("hint-demo-weir")!, p), .done)
    }

    func testClosingWordsDoNotNameAStepAhead() {
        let market = pack.hint("hint-demo-market")!
        XCTAssertEqual(engine.closes(market, onRiver), nil, "locked-after hints say nothing about a step ahead")
        XCTAssertEqual(engine.closes(pack.hint("hint-demo-kite")!, onRiver), "Do it by Day 3")
    }

    func testAskAnswersFromHintsButNotHiddenOnes() {
        let hidden = engine.hiddenGuides(onRiver)
        let miss = Guide.answer("What can I miss?", in: pack, hidden: hidden)
        XCTAssertTrue(miss?.text.contains("Day 3") == true, miss?.text ?? "nil")
        let tower = Guide.find("hidden fight tower", in: pack, hidden: hidden).map(\.id)
        XCTAssertFalse(tower.contains("hint-demo-crow"))
    }
}
