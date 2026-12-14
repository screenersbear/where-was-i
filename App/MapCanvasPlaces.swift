import SwiftUI

/// Where things sit on the map as it's shown now: each mark, and the count badge beside a crowd of them.
extension MapCanvas {
    /// The marks' places in points across and down the picture as it's shown now.
    func screenPoints(_ marks: [MapMark], _ shown: CGSize) -> [(id: String, x: Double, y: Double)] {
        let w = Double(shown.width), h = Double(shown.height)
        return marks.map { mark -> (id: String, x: Double, y: Double) in (id: mark.id, x: mark.pin.x * w, y: mark.pin.y * h) }
    }

    /// Where every other mark, crowd dot and count badge sits on screen, for keeping the picked mark's name clear of them.
    func otherPoints(_ picked: String, lone: Set<String>, crowdIDs: Set<String>, badges: [CGPoint],
                     _ origin: CGPoint, _ shown: CGSize) -> [CGPoint] {
        var points: [CGPoint] = []
        for mark in marks where (lone.contains(mark.id) || crowdIDs.contains(mark.id)) && mark.id != picked {
            points.append(pinPoint(mark, origin, shown))
        }
        return points + badges
    }

    /// Where each crowd's count badge goes: beside its marks, on the side clear of the other marks and the
    /// waypoint flag (MapBadgePlace), in the same order as crowds.
    func badgePoints(_ crowds: [MapCluster], lone: Set<String>, _ origin: CGPoint, _ shown: CGSize,
                     _ size: CGSize) -> [CGPoint] {
        let flag: CGPoint? = marks.first { $0.id == waypoint && lone.contains($0.id) }.map { mark -> CGPoint in
            let p = pinPoint(mark, origin, shown)
            return CGPoint(x: p.x + 26, y: p.y - 28)   // the flag drawn at the mark's top right (MapPinMark)
        }
        let loneAt = marks.filter { lone.contains($0.id) }.map { pinPoint($0, origin, shown) }
        return crowds.map { group -> CGPoint in
            let centre = CGPoint(x: origin.x + CGFloat(group.x), y: origin.y + CGFloat(group.y))
            let members = marks.filter { group.ids.contains($0.id) }.map { pinPoint($0, origin, shown) }
            let otherCrowds = crowds.filter { $0.key != group.key }.map { other -> CGPoint in
                CGPoint(x: origin.x + CGFloat(other.x), y: origin.y + CGFloat(other.y))
            }
            return MapBadgePlace.point(for: centre, members: members, others: loneAt + otherCrowds, flag: flag, in: size)
        }
    }

    func pinPoint(_ mark: MapMark, _ origin: CGPoint, _ shown: CGSize) -> CGPoint {
        CGPoint(x: origin.x + CGFloat(mark.pin.x) * shown.width, y: origin.y + CGFloat(mark.pin.y) * shown.height)
    }
}
