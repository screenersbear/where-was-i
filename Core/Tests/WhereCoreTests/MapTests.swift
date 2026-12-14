import XCTest
@testable import WhereCore

/// Region maps and their pins: the demo book's maps load, and the marks follow the log's states and hiding.
final class MapTests: XCTestCase {
    let pack = try! Pack.load(from: ConformanceTests.repo.appendingPathComponent("Packs/demo/pack.json"))
    let chapters = try! Pack.load(from: ConformanceTests.repo.appendingPathComponent("Packs/demo-chapters/pack.json"))
    var engine: Engine { Engine(pack: pack) }

    func testMapsLoadAndPacksWithoutStillLoad() {
        XCTAssertTrue(pack.hasMaps)
        XCTAssertEqual(pack.regionMaps(in: "river").map(\.id), ["river-1", "river-2"])
        XCTAssertEqual(pack.mappedAreas.map(\.id), ["town", "river", "hills"])
        XCTAssertEqual(pack.mapFor("q-reed-flute")?.id, "river-1")
        XCTAssertEqual(pack.pin(for: "river-2")?.isArea, true)
        XCTAssertFalse(chapters.hasMaps, "a pack with no maps still loads")
        XCTAssertNil(chapters.pin(for: "c1-1"))
    }

    func testMarksFollowTheLog() {
        let p = GameProgress(day: 2, done: ["town-0", "river-1"], active: ["river-2"])
        let marks = Dictionary(uniqueKeysWithValues: engine.marks(on: "river-1", p).map { ($0.id, $0.entry.state) })
        XCTAssertEqual(marks["river-1"], .done)
        XCTAssertEqual(marks["river-2"], .started)
        XCTAssertEqual(marks["q-reed-flute"], .open)
        XCTAssertEqual(marks["q-island-bell"], .later)
        XCTAssertTrue(engine.marks(on: "river-2", p).isEmpty, "a story step further on stays off the map")
    }

    func testReplayShowsEveryMark() {
        var p = GameProgress(day: 1, done: [], active: [])
        p.mode = "replay"
        XCTAssertEqual(engine.marks(on: "river-2", p).first?.entry.state, .later)
        XCTAssertTrue(engine.showsOnMap("river-3", p))
    }

    /// Story steps show their kind's mark, not a number, so no two pins on one map read the same,
    /// and each quest's number is the one the log gives it.
    func testPinNumbersAreUniqueAndMatchTheLog() {
        var p = GameProgress(day: 1, done: [], active: [])
        p.mode = "replay"
        let marks = engine.marks(on: "river-1", p)
        let numbers = marks.map(\.number).filter { $0 > 0 }
        XCTAssertEqual(numbers.count, Set(numbers).count, "no number shows twice on a map")
        XCTAssertEqual(marks.first { $0.id == "river-1" }?.number, 0, "a story step shows the story's mark")
        for m in marks where !m.entry.isStory { XCTAssertEqual(m.number, pack.logNumber(m.id)) }
    }
}
