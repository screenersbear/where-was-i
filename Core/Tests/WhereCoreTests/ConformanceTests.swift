import Foundation
import XCTest
@testable import WhereCore

/// Runs the same find-my-spot cases as tools/spot_ref.py, on the demo pack (and on a real pack when
/// WHERE_PACK and WHERE_CASES point at one, which the Mac setup does).
final class ConformanceTests: XCTestCase {
    static let repo = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    struct Cases: Decodable { var cases: [Case] }
    struct Case: Decodable {
        var name: String
        var answers: SpotAnswers
        var time: String?
        var stats: [String: String]?
        var replay: Replay?
        var expect: Expect
    }
    struct Replay: Decodable {
        var done: [String]?
        var counts: [String: Int]?
        var chapter: Int?
        var step: String?
    }
    struct Expect: Decodable {
        var active: [String]?
        var doneIncludes: [String]?
        var notDone: [String]?
        var nextUpFirst: String?
        var area: String?
        var readyIncludes: [String]?
        var notReady: [String]?
        /// Why a quest waits, in the Python mirror's words ("story:c4-1", "part:2").
        var laterReasons: [String: String]?
        var laterIncludes: [String]?
        var previouslyOn: [String]?
        var chapter: Int?
        var missedIncludes: [String]?
        var notMissed: [String]?
        var missedFirstIn: [String: String]?
    }

    func run(pack packURL: URL, cases casesURL: URL) throws {
        let pack = try Pack.load(from: packURL)
        let cases = try JSONDecoder().decode(Cases.self, from: Data(contentsOf: casesURL)).cases
        let engine = Engine(pack: pack)
        XCTAssertFalse(cases.isEmpty)
        for c in cases {
            let spot = engine.findSpot(c.answers)
            var progress = GameProgress(day: c.answers.day, time: c.time, done: spot.done, active: spot.active,
                                        stats: c.stats ?? [:])
            progress.answers = c.answers
            if let r = c.replay {
                progress = GameProgress(done: Set(pack.steps.map(\.id)).union(r.done ?? []))
                progress.mode = "replay"
                progress.counts = r.counts ?? [:]
                progress.replayChapter = r.chapter
                progress.replayStep = r.step
            }
            let e = c.expect
            let missed = engine.missed(progress)
            let missedIDs = Set(missed.flatMap { $0.items.map(\.id) })
            if let want = e.chapter { XCTAssertEqual(engine.currentChapter(progress), want, "\(c.name): chapter") }
            if let want = e.missedIncludes { XCTAssertTrue(Set(want).isSubset(of: missedIDs), "\(c.name): missed") }
            if let want = e.notMissed { XCTAssertTrue(Set(want).isDisjoint(with: missedIDs), "\(c.name): not missed") }
            for (area, id) in e.missedFirstIn ?? [:] {
                XCTAssertEqual(missed.first { $0.id == area }?.items.first?.id, id, "\(c.name): first missed in \(area)")
            }
            if let want = e.active { XCTAssertEqual(Set(want), progress.active, c.name) }
            if let want = e.doneIncludes { XCTAssertTrue(Set(want).isSubset(of: progress.done), "\(c.name): done") }
            if let want = e.notDone { XCTAssertTrue(Set(want).isDisjoint(with: progress.done), "\(c.name): not done") }
            if let want = e.nextUpFirst { XCTAssertEqual(engine.nextUp(progress).first?.id, want, c.name) }
            if let want = e.previouslyOn { XCTAssertEqual(engine.previouslyOn(progress).map(\.id), want, c.name) }
            if let area = e.area {
                let list = engine.sideQuests(progress, area: area)
                if let want = e.readyIncludes {
                    XCTAssertTrue(Set(want).isSubset(of: Set(list.ready.map(\.id))), "\(c.name): ready")
                }
                if let want = e.laterIncludes {
                    XCTAssertTrue(Set(want).isSubset(of: Set(list.later.map(\.quest.id))), "\(c.name): later")
                }
                if let want = e.notReady {
                    XCTAssertTrue(Set(want).isDisjoint(with: Set(list.ready.map(\.id))), "\(c.name): not ready")
                }
                for (id, want) in e.laterReasons ?? [:] {
                    let got = list.later.first { $0.quest.id == id }.map { ConformanceTests.code($0.reason) }
                    XCTAssertEqual(got, want, "\(c.name): why \(id) waits")
                }
            }
        }
    }

    func testDemoPack() throws {
        try run(pack: Self.repo.appendingPathComponent("Packs/demo/pack.json"),
                cases: Self.repo.appendingPathComponent("checks/spots-demo.json"))
    }

    func testRealPackWhenGiven() throws {
        let env = ProcessInfo.processInfo.environment
        guard let pack = env["WHERE_PACK"], let cases = env["WHERE_CASES"] else {
            throw XCTSkip("No real pack given; the Mac setup runs this one.")
        }
        try run(pack: URL(fileURLWithPath: pack), cases: URL(fileURLWithPath: cases))
    }

    func testChapterDemoPack() throws {
        try run(pack: Self.repo.appendingPathComponent("Packs/demo-chapters/pack.json"),
                cases: Self.repo.appendingPathComponent("checks/spots-demo-chapters.json"))
    }

    func testOldSavesStillLoad() throws {
        let old = #"{"day":2,"done":["a"],"active":[],"stats":{},"updatedAt":0}"#
        let p = try JSONDecoder().decode(GameProgress.self, from: Data(old.utf8))
        XCTAssertFalse(p.isReplay)
        XCTAssertNil(p.counts)
    }

    func testReplayAndBackKeepsFirstRunPlace() throws {
        let pack = try Pack.load(from: Self.repo.appendingPathComponent("Packs/demo-chapters/pack.json"))
        let story = Set(pack.steps.map(\.id))
        var p = GameProgress(done: ["c1-1", "c1-2", "q-harbor-nets"], active: ["c2-1"])
        p.startReplay(storySteps: story)
        XCTAssertTrue(p.isReplay)
        XCTAssertTrue(story.isSubset(of: p.done))
        p.done.insert("q-dunes-race")            // ticked while replaying
        p.startReplay(storySteps: story)         // a second check-in keeps the first-run place it already has
        p.endReplay(storySteps: story)
        XCTAssertFalse(p.isReplay)
        XCTAssertEqual(p.active, ["c2-1"])
        XCTAssertEqual(p.done, ["c1-1", "c1-2", "q-harbor-nets", "q-dunes-race"])
        XCTAssertNil(p.firstRun)
        let saved = try JSONEncoder().encode(p)
        XCTAssertEqual(try JSONDecoder().decode(GameProgress.self, from: saved), p)
    }

    func testNoSpoilersInDemo() throws {
        let pack = try Pack.load(from: Self.repo.appendingPathComponent("Packs/demo/pack.json"))
        XCTAssertTrue(Engine(pack: pack).spoilers().isEmpty)
    }

    func testWindowsCrossMidnight() {
        let night = Hours(from: "22:00", to: "06:00")
        XCTAssertTrue(Engine.inWindow("23:30", night))
        XCTAssertTrue(Engine.inWindow("03:00", night))
        XCTAssertFalse(Engine.inWindow("12:00", night))
        XCTAssertTrue(Engine.inWindow(nil, night))
    }

    /// A lock reason in tools/spot_ref.py's words.
    static func code(_ r: Engine.LockReason) -> String {
        switch r {
        case .after(let id): return "after:" + id
        case .story(let id): return "story:" + id
        case .fromDay(let n): return "day:\(n)"
        case .fromChapter(let n): return "chapter:\(n)"
        case .notOpenIn(let n): return "closed:\(n)"
        case .onlyIn(let n): return "only:\(n)"
        case .laterPart(let n): return "part:\(n)"
        case .shutAfter(let n): return "shut:\(n)"
        case .needs(let stat, let level): return "needs:\(stat):\(level)"
        }
    }
}
