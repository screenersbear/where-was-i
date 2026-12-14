import XCTest
@testable import WhereCore

/// Crowded marks: close ones are drawn as one group with a count, far ones stay on their own, and the
/// picked mark never hides inside a group.
final class MapClusterTests: XCTestCase {
    typealias Point = (id: String, x: Double, y: Double)

    func testClosePointsGroup() {
        let points: [Point] = [(id: "a", x: 100, y: 100), (id: "b", x: 110, y: 104), (id: "c", x: 104, y: 112)]
        let groups = MapCluster.group(points: points, minDistance: 36)
        XCTAssertEqual(groups.count, 1)
        XCTAssertEqual(groups[0].ids, ["a", "b", "c"])
        XCTAssertFalse(groups[0].isSingle)
        XCTAssertEqual(groups[0].x, 314.0 / 3, accuracy: 0.001, "the group sits in the middle of its marks")
        XCTAssertEqual(groups[0].y, 316.0 / 3, accuracy: 0.001)
    }

    func testFarPointsStaySingle() {
        let points: [Point] = [(id: "a", x: 0, y: 0), (id: "b", x: 36, y: 0), (id: "c", x: 0, y: 200)]
        let groups = MapCluster.group(points: points, minDistance: 36)
        XCTAssertEqual(groups.map(\.ids), [["a"], ["b"], ["c"]])
        XCTAssertTrue(groups.allSatisfy(\.isSingle))
        XCTAssertEqual(groups[1].x, 36)
    }

    func testPickedStaysAlone() {
        let points: [Point] = [(id: "a", x: 50, y: 50), (id: "picked", x: 51, y: 50), (id: "b", x: 52, y: 51)]
        let groups = MapCluster.group(points: points, minDistance: 36, alone: ["picked"])
        XCTAssertEqual(groups.map(\.ids), [["a", "b"], ["picked"]])
        XCTAssertEqual(groups[1].x, 51, "the picked mark keeps its own place")
    }

    func testCrowdedMapGroupsApartAndKeepsEveryMark() {
        // Thirty marks in a tight ring and a few far away, like a busy town on a big map.
        var points: [Point] = (0..<30).map { i in
            let a = Double(i) / 30 * 2 * Double.pi
            return (id: "q\(i)", x: 200 + cos(a) * 40, y: 200 + sin(a) * 40)
        }
        points += [(id: "far1", x: 600, y: 200), (id: "far2", x: 200, y: 700)]
        let groups = MapCluster.group(points: points, minDistance: 36)
        XCTAssertEqual(groups.flatMap(\.ids).sorted(), points.map(\.id).sorted(), "no mark is lost or doubled")
        for (i, g) in groups.enumerated() {
            for h in groups[(i + 1)...] {
                XCTAssertGreaterThanOrEqual(hypot(g.x - h.x, g.y - h.y), 36, "no two drawn marks overlap")
            }
        }
        XCTAssertTrue(groups.contains { $0.ids == ["far1"] })
        XCTAssertEqual(groups.first?.ids.first, "q0", "groups keep the marks' order")
    }

    func testZeroDistanceGroupsNothing() {
        let points: [Point] = [(id: "a", x: 0, y: 0), (id: "b", x: 0, y: 0)]
        XCTAssertEqual(MapCluster.group(points: points, minDistance: 0).count, 2)
        XCTAssertTrue(MapCluster.group(points: [], minDistance: 36).isEmpty)
    }

    func testSmallestGap() {
        let points: [Point] = [(id: "a", x: 0, y: 0), (id: "b", x: 3, y: 4), (id: "c", x: 100, y: 0)]
        XCTAssertEqual(MapCluster.smallestGap(points), 5, accuracy: 0.0001)
        XCTAssertEqual(MapCluster.smallestGap([(id: "a", x: 0, y: 0)]), 0)
    }
}
