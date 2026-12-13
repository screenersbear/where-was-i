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
        var expect: Expect
    }
    struct Expect: Decodable {
        var active: [String]?
        var doneIncludes: [String]?
        var notDone: [String]?
        var nextUpFirst: String?
        var area: String?
        var readyIncludes: [String]?
        var laterIncludes: [String]?
        var previouslyOn: [String]?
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
            let e = c.expect
            if let want = e.active { XCTAssertEqual(Set(want), spot.active, c.name) }
            if let want = e.doneIncludes { XCTAssertTrue(Set(want).isSubset(of: spot.done), "\(c.name): done") }
            if let want = e.notDone { XCTAssertTrue(Set(want).isDisjoint(with: spot.done), "\(c.name): not done") }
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
}
