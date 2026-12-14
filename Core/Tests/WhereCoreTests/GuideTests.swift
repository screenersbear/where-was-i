import XCTest
@testable import WhereCore

/// Ask answers from the whole guide: how the game works first, a quest only when the quest is the answer.
final class GuideTests: XCTestCase {
    let pack = try! Pack.load(from: ConformanceTests.repo.appendingPathComponent("Packs/demo/pack.json"))

    func testStrongerIsAboutHowTheGameWorksNotAQuest() {
        // The kite quest's reward says Strength; it used to come back as the answer.
        let answer = Guide.answer("How do I level up? How do I get stronger?", in: pack)
        XCTAssertTrue(answer?.text.contains("only goes up when you finish a quest") == true, answer?.text ?? "nil")
        XCTAssertNil(answer?.link)
    }

    func testRealQuestions() {
        XCTAssertTrue(Guide.answer("how do I get more time", in: pack)?.text.contains("add a day") == true)
        XCTAssertTrue(Guide.answer("where do I buy potions", in: pack)?.text.contains("general store") == true)
    }

    func testAQuestByNameStillOpensIt() {
        let answer = Guide.answer("Where is the reed flute?", in: pack)
        XCTAssertEqual(answer?.link?.id, "q-reed-flute")
    }

    func testHardOnlyNotesFollowHisDifficulty() {
        let normal = Guide.find("what changes on hard", in: pack, difficulty: "Normal").map(\.id)
        XCTAssertFalse(normal.contains("f-hard-potions"))
        let hard = Guide.answer("what changes on hard", in: pack, difficulty: "Hard")
        XCTAssertTrue(hard?.text.contains("half as much") == true)
    }

    func testStems() {
        XCTAssertEqual(Guide.stem("stronger"), "strong")
        XCTAssertEqual(Guide.stem("potions"), "potion")
        XCTAssertEqual(Guide.stem("days"), "day")
    }

    func testBossPagesAnswerWhatItIsWeakTo() {
        let answer = Guide.answer("What is the reed snapper weak to?", in: pack)
        XCTAssertEqual(answer?.page, "g-reed-snapper")
        XCTAssertTrue(answer?.text.contains("Fire") == true, answer?.text ?? "nil")
        let phases = Guide.answer("how do I beat the reed snapper phase 2", in: pack)
        XCTAssertEqual(phases?.page, "g-reed-snapper")
    }

    func testBossesAheadStayHiddenOnAFirstRun() {
        let engine = Engine(pack: pack)
        let early = GameProgress(done: ["town-0", "river-1"], active: ["river-2"])
        XCTAssertTrue(engine.shows(pack.guide("g-reed-snapper")!, early))
        XCTAssertFalse(engine.shows(pack.guide("g-tower-crow")!, early), "a boss further on would spoil the story")
        let hidden = engine.hiddenGuides(early)
        XCTAssertTrue(hidden.contains("g-tower-crow"))
        XCTAssertFalse(Guide.find("tower crow", in: pack, hidden: hidden).contains { $0.kind == .guide })
        XCTAssertEqual(pack.bossGuide(forStep: "river-2")?.id, "g-reed-snapper")
    }
}
