import Foundation

/// Marks that sit too close to tell apart at the map's current zoom, drawn as one mark with a count.
/// Pins keep their real places: grouping only decides what's drawn. Points come in whatever units the
/// caller uses (the map passes screen points, so the groups change as he zooms in and out).
public struct MapCluster: Hashable {
    /// The marks in this group, in the order they came in.
    public var ids: [String]
    /// Where the group's mark goes: the middle of its marks.
    public var x: Double
    public var y: Double

    public init(ids: [String], x: Double, y: Double) {
        self.ids = ids
        self.x = x
        self.y = y
    }

    /// One mark on its own, drawn as itself.
    public var isSingle: Bool { ids.count < 2 }

    /// A name for the group that stays the same while it holds the same marks.
    public var key: String { ids.joined(separator: "|") }

    /// Groups points that sit closer than `minDistance` to a group's middle, merging groups until no two
    /// middles are that close. Ids in `alone` (the picked mark) always stay on their own. Groups come back
    /// in the order of their first point.
    public static func group(points: [(id: String, x: Double, y: Double)], minDistance: Double,
                             alone: Set<String> = []) -> [MapCluster] {
        var groups: [ClusterBuild] = []
        var fixed: [ClusterBuild] = []
        for (n, p) in points.enumerated() {
            if alone.contains(p.id) || minDistance <= 0 {
                fixed.append(ClusterBuild(n, p.x, p.y))
                continue
            }
            var best: Int?
            var bestGap = minDistance
            for (i, g) in groups.enumerated() {
                let gap = hypot(g.x - p.x, g.y - p.y)
                if gap < bestGap { bestGap = gap; best = i }
            }
            if let b = best { groups[b].add(n, p.x, p.y) } else { groups.append(ClusterBuild(n, p.x, p.y)) }
        }
        // Joining moves a group's middle, which can bring it close to another: join until none are.
        var joined = true
        while joined {
            joined = false
            outer: for i in 0..<groups.count {
                for j in (i + 1)..<groups.count where hypot(groups[i].x - groups[j].x, groups[i].y - groups[j].y) < minDistance {
                    groups[i].absorb(groups[j])
                    groups.remove(at: j)
                    joined = true
                    break outer
                }
            }
        }
        return (groups + fixed)
            .sorted { ($0.members.min() ?? 0) < ($1.members.min() ?? 0) }
            .map { g in MapCluster(ids: g.members.sorted().map { points[$0].id }, x: g.x, y: g.y) }
    }

    /// The smallest distance between any two of these points, or 0 when there are fewer than two.
    public static func smallestGap(_ points: [(id: String, x: Double, y: Double)]) -> Double {
        guard points.count > 1 else { return 0 }
        var gap = Double.greatestFiniteMagnitude
        for i in 0..<points.count {
            for j in (i + 1)..<points.count {
                gap = min(gap, hypot(points[i].x - points[j].x, points[i].y - points[j].y))
            }
        }
        return gap
    }
}

/// A group while it's being built: which points (by their place in the list) and the sum of their places.
private struct ClusterBuild {
    var members: [Int]
    var sumX: Double
    var sumY: Double

    init(_ n: Int, _ x: Double, _ y: Double) {
        members = [n]
        sumX = x
        sumY = y
    }

    var x: Double { sumX / Double(max(members.count, 1)) }
    var y: Double { sumY / Double(max(members.count, 1)) }

    mutating func add(_ n: Int, _ px: Double, _ py: Double) {
        members.append(n)
        sumX += px
        sumY += py
    }

    mutating func absorb(_ other: ClusterBuild) {
        members += other.members
        sumX += other.sumX
        sumY += other.sumY
    }
}
