import SwiftUI

/// Where the picked mark's name plate goes. It tries above the mark, below it (centred, or reaching left or
/// right from it) and to either side, keeps each try inside the map, and takes the one that covers least of
/// the mark itself, the other marks, and the strip under each other mark where a map prints its place name.
/// So "The Reed Flute" never sits on "North dock" when there's a free side.
enum MapTagPlace {
    /// Half the plate's height.
    static let half: CGFloat = 11
    /// How far the plate keeps from the picked mark's middle, above or below.
    static let clear: CGFloat = 30

    static func point(for p: CGPoint, width: CGFloat, others: [CGPoint], in size: CGSize) -> CGPoint {
        let reach = max(width / 2 - 4, 0)
        let side = 26 + width / 2
        let tries: [CGPoint] = [
            CGPoint(x: p.x, y: p.y - clear - half),
            CGPoint(x: p.x, y: p.y + clear + half),
            CGPoint(x: p.x - reach, y: p.y - clear - half),
            CGPoint(x: p.x + reach, y: p.y - clear - half),
            CGPoint(x: p.x - reach, y: p.y + clear + half),
            CGPoint(x: p.x + reach, y: p.y + clear + half),
            CGPoint(x: p.x + side, y: p.y),
            CGPoint(x: p.x - side, y: p.y)
        ]
        let own = CGRect(x: p.x - 20, y: p.y - 20, width: 40, height: 40)
        var best = clamp(tries[0], width: width, size: size)
        var bestCost = CGFloat.greatestFiniteMagnitude
        for (i, t) in tries.enumerated() {
            let c = clamp(t, width: width, size: size)
            let plate = CGRect(x: c.x - width / 2, y: c.y - half, width: width, height: half * 2)
            // A small cost for order, so on a tie the plate sits above, then below, then beside.
            var cost = CGFloat(i) * 0.5 + area(plate, own) * 4
            for o in others {
                let mark = CGRect(x: o.x - 18, y: o.y - 18, width: 36, height: 36)
                let name = CGRect(x: o.x - 44, y: o.y + 10, width: 88, height: 30)
                cost += area(plate, mark) * 3 + area(plate, name)
            }
            if cost < bestCost {
                bestCost = cost
                best = c
            }
        }
        return best
    }

    /// Keeps the whole plate inside the map, 4 points from each edge.
    private static func clamp(_ p: CGPoint, width: CGFloat, size: CGSize) -> CGPoint {
        let x = min(max(p.x, width / 2 + 4), max(width / 2 + 4, size.width - width / 2 - 4))
        let y = min(max(p.y, half + 4), max(half + 4, size.height - half - 4))
        return CGPoint(x: x, y: y)
    }

    private static func area(_ a: CGRect, _ b: CGRect) -> CGFloat {
        let r = a.intersection(b)
        return r.isNull ? 0 : r.width * r.height
    }
}

/// Where a crowd's count badge goes. Drawn on the crowd's middle it would sit on the marks it stands for and on
/// whatever the picture shows there (a lamp post, a fountain), so it sits just beside them instead, on the side
/// that covers least of the other marks, the waypoint flag and the picked mark's name plate, as the name plate does.
/// Small dots keep showing where each of its marks really is.
enum MapBadgePlace {
    /// Half the badge's drawn disc, with a little room round it.
    static let half: CGFloat = 17

    /// flag is the middle of the waypoint flag, when one shows.
    static func point(for centre: CGPoint, members: [CGPoint], others: [CGPoint], flag: CGPoint?,
                      in size: CGSize) -> CGPoint {
        let reach = members.map { m -> CGFloat in
            let dx = m.x - centre.x, dy = m.y - centre.y
            return (dx * dx + dy * dy).squareRoot()
        }.max() ?? 0
        let d = reach + half + 4
        let diag = d * 0.7071
        // Up and right first, the usual place for a count, then the other corners, then straight out.
        let tries: [CGPoint] = [
            CGPoint(x: centre.x + diag, y: centre.y - diag),
            CGPoint(x: centre.x - diag, y: centre.y - diag),
            CGPoint(x: centre.x + diag, y: centre.y + diag),
            CGPoint(x: centre.x - diag, y: centre.y + diag),
            CGPoint(x: centre.x + d, y: centre.y),
            CGPoint(x: centre.x - d, y: centre.y),
            CGPoint(x: centre.x, y: centre.y - d),
            CGPoint(x: centre.x, y: centre.y + d)
        ]
        var best = clamp(tries[0], size: size)
        var bestCost = CGFloat.greatestFiniteMagnitude
        for (i, t) in tries.enumerated() {
            let c = clamp(t, size: size)
            let badge = CGRect(x: c.x - half, y: c.y - half, width: half * 2, height: half * 2)
            var cost = CGFloat(i) * 0.5
            for m in members { cost += overlap(badge, CGRect(x: m.x - 6, y: m.y - 6, width: 12, height: 12)) * 4 }
            for o in others { cost += overlap(badge, CGRect(x: o.x - 18, y: o.y - 18, width: 36, height: 36)) * 3 }
            if let f = flag { cost += overlap(badge, CGRect(x: f.x - 10, y: f.y - 10, width: 20, height: 20)) * 4 }
            if cost < bestCost {
                bestCost = cost
                best = c
            }
        }
        return best
    }

    /// Keeps the whole 44 point button inside the map.
    private static func clamp(_ p: CGPoint, size: CGSize) -> CGPoint {
        let x = min(max(p.x, 22), max(22, size.width - 22))
        let y = min(max(p.y, 22), max(22, size.height - 22))
        return CGPoint(x: x, y: y)
    }

    private static func overlap(_ a: CGRect, _ b: CGRect) -> CGFloat {
        let r = a.intersection(b)
        return r.isNull ? 0 : r.width * r.height
    }
}
