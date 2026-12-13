import SwiftUI
import QuartzCore

/// A guide book's size in points: cover width and height, and how thick it is.
struct BookSize: Equatable {
    var w: CGFloat
    var h: CGFloat
    var t: CGFloat
}

/// Where one book stands in the shelf's shared 3D space.
struct BookPose: Equatable {
    var x: CGFloat = 0
    var y: CGFloat = 0
    var z: CGFloat = 0
    /// Turn about the upright axis, in radians: negative shows the spine, positive the page edge.
    var yaw: Double = 0
    /// Tip toward him, in radians: negative shows the top edge.
    var pitch: Double = 0
    /// 0 shut, 1 the cover swung all the way open on the spine.
    var open: Double = 0
}

/// The flat parts a book is drawn from, back to front.
enum BookFace: CaseIterable, Hashable {
    case top, spine, edge, tabs, page, inside, front
}

/// One camera for the whole shelf, so every book sits in the same perspective (as on his
/// Documenting Fictions shelf). `center` is where the eye looks, in the shelf's own coordinates.
struct BookCamera: Equatable {
    var center: CGPoint
    var distance: CGFloat = 900
}

/// Turns each flat face of a book into a projection, the same maths as tools/shelf_proto.py.
/// Matrices use Core Animation's row-vector order: a point times the matrix.
struct BookGeometry {
    let size: BookSize
    let pose: BookPose
    let camera: BookCamera

    /// How far the fore-edge tabs stick out past the pages.
    static let tabReach: CGFloat = 14

    func faceSize(_ face: BookFace) -> CGSize {
        let w = size.w, h = size.h, t = size.t
        switch face {
        case .front, .inside: return CGSize(width: w, height: h)
        case .page: return CGSize(width: w - 3, height: h - 4)
        case .spine: return CGSize(width: t, height: h)
        case .edge: return CGSize(width: t - 1, height: h - 4)
        case .top: return CGSize(width: w - 3, height: t - 1)
        case .tabs: return CGSize(width: 12 + Self.tabReach, height: h - 12)
        }
    }

    /// The face's own (u, v) points onto the book: the book's middle is (0, 0, 0), y runs down,
    /// z comes toward him.
    private func placement(_ face: BookFace) -> CATransform3D {
        let w = size.w, h = size.h, t = size.t
        switch face {
        case .front: return .rows((1, 0, 0), (0, 1, 0), (0, 0, 1), move: (-w / 2, -h / 2, t / 2))
        case .inside: return .rows((-1, 0, 0), (0, 1, 0), (0, 0, 1), move: (w / 2, -h / 2, t / 2))
        case .page: return .rows((1, 0, 0), (0, 1, 0), (0, 0, 1), move: (-w / 2 + 1, -h / 2 + 2, t / 2 - 1))
        case .spine: return .rows((0, 0, 1), (0, 1, 0), (1, 0, 0), move: (-w / 2, -h / 2, -t / 2))
        case .edge: return .rows((0, 0, -1), (0, 1, 0), (1, 0, 0), move: (w / 2 - 2, -h / 2 + 2, t / 2))
        case .top: return .rows((1, 0, 0), (0, 0, 1), (0, 1, 0), move: (-w / 2 + 1, -h / 2 + 2, -t / 2))
        case .tabs: return .rows((1, 0, 0), (0, 1, 0), (0, 0, 1), move: (w / 2 - 12, -h / 2 + 6, t / 2 - 1.5))
        }
    }

    func matrix(_ face: BookFace) -> CATransform3D {
        var m = placement(face)
        if (face == .front || face == .inside) && pose.open > 0 {
            // The cover swings on its hinge, where the spine meets the front.
            let hinge = CATransform3DMakeTranslation(size.w / 2, 0, -size.t / 2)
            let back = CATransform3DMakeTranslation(-size.w / 2, 0, size.t / 2)
            m = m.then(hinge).then(.turnY(pose.open * 178 * .pi / 180)).then(back)
        }
        var eye = CATransform3DIdentity
        eye.m34 = -1 / camera.distance
        return m.then(.turnX(pose.pitch)).then(.turnY(pose.yaw))
            .then(CATransform3DMakeTranslation(pose.x, pose.y, pose.z))
            .then(eye)
            .then(CATransform3DMakeTranslation(camera.center.x, camera.center.y, 0))
    }

    /// Where a point on a face lands on screen.
    func point(_ face: BookFace, _ p: CGPoint) -> CGPoint {
        point(matrix(face), p)
    }

    private func point(_ m: CATransform3D, _ p: CGPoint) -> CGPoint {
        let x = p.x * m.m11 + p.y * m.m21 + m.m41
        let y = p.x * m.m12 + p.y * m.m22 + m.m42
        let w = p.x * m.m14 + p.y * m.m24 + m.m44
        return CGPoint(x: x / w, y: y / w)
    }

    /// The face's four corners on screen.
    func quad(_ face: BookFace) -> [CGPoint] {
        let m = matrix(face), s = faceSize(face)
        return [.zero, CGPoint(x: s.width, y: 0), CGPoint(x: s.width, y: s.height), CGPoint(x: 0, y: s.height)]
            .map { point(m, $0) }
    }

    /// A face is drawn only while it faces him: its corners still go round clockwise on screen.
    func isVisible(_ face: BookFace) -> Bool {
        let q = quad(face)
        var area: CGFloat = 0
        for i in 0..<4 {
            let a = q[i], b = q[(i + 1) % 4]
            area += a.x * b.y - b.x * a.y
        }
        return area > 1
    }

    /// The box around a part of a face, on screen (for the buttons laid over the drawing).
    func box(_ face: BookFace, _ rect: CGRect) -> CGRect {
        let m = matrix(face)
        let pts = [rect.origin, CGPoint(x: rect.maxX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.maxY),
                   CGPoint(x: rect.minX, y: rect.maxY)].map { point(m, $0) }
        let xs = pts.map(\.x), ys = pts.map(\.y)
        return CGRect(x: xs.min()!, y: ys.min()!, width: xs.max()! - xs.min()!, height: ys.max()! - ys.min()!)
    }

    /// Where the floor is under the book, and how wide the book looks there.
    func floor(gap: CGFloat) -> (center: CGPoint, width: CGFloat) {
        var level = pose
        level.yaw = 0; level.pitch = 0; level.open = 0
        let flat = BookGeometry(size: size, pose: level, camera: camera)
        let m = flat.matrix(.front)
        let left = flat.point(m, CGPoint(x: 0, y: size.h + gap))
        let right = flat.point(m, CGPoint(x: size.w, y: size.h + gap))
        return (CGPoint(x: (left.x + right.x) / 2, y: (left.y + right.y) / 2), right.x - left.x)
    }
}

extension CATransform3D {
    /// A transform from its three axis rows and a move.
    static func rows(_ r1: (CGFloat, CGFloat, CGFloat), _ r2: (CGFloat, CGFloat, CGFloat),
                     _ r3: (CGFloat, CGFloat, CGFloat), move: (CGFloat, CGFloat, CGFloat)) -> CATransform3D {
        var m = CATransform3DIdentity
        (m.m11, m.m12, m.m13) = r1
        (m.m21, m.m22, m.m23) = r2
        (m.m31, m.m32, m.m33) = r3
        (m.m41, m.m42, m.m43) = move
        return m
    }

    /// About the upright axis: a positive angle brings the right side toward him.
    static func turnY(_ a: Double) -> CATransform3D {
        let c = CGFloat(cos(a)), s = CGFloat(sin(a))
        return .rows((c, 0, s), (0, 1, 0), (-s, 0, c), move: (0, 0, 0))
    }

    /// About the side-to-side axis: a positive angle brings the bottom toward him.
    static func turnX(_ a: Double) -> CATransform3D {
        let c = CGFloat(cos(a)), s = CGFloat(sin(a))
        return .rows((1, 0, 0), (0, c, s), (0, -s, c), move: (0, 0, 0))
    }

    /// This transform, then the next one.
    func then(_ next: CATransform3D) -> CATransform3D { CATransform3DConcat(self, next) }
}
