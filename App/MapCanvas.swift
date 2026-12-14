import SwiftUI
import UIKit

/// The map itself: the picture filling its box, pannable and pinch-zoomable, with the marks on top.
/// Marks keep their size at any zoom, so they stay easy to tap. The legend and the zoom buttons sit
/// in a strip outside the map (above it in Red Dead, under it elsewhere). In Rebirth the map runs edge to
/// edge under the screen's other parts, as in the game, and the strip floats on the map's top.
/// Marks too close to tell apart at the current zoom are drawn as one mark with a count (MapCluster), set just
/// beside small dots where they really are, so it covers neither them nor the picture under them:
/// tapping it zooms in on them, and at the closest zoom it lists them under the map to pick one.
/// The picked mark always stays on its own with its name.
struct MapCanvas: View {
    @Environment(\.packStyle) private var style
    let image: UIImage?
    let map: RegionMap
    let marks: [MapMark]
    let selected: String?
    let waypoint: String?
    /// A mark to bring to the middle when the map first shows, and how far to zoom in on it.
    let centerOn: String?
    let centerZoom: CGFloat
    /// How much of the map's top and bottom the screen's other parts cover (Rebirth's band and panel).
    var covered = EdgeInsets()
    /// The legend and zoom buttons sit on top of the map, which has no frame round it.
    var floating = false
    /// Marks still on top of each other at the closest zoom, to list under the map.
    let crowd: ([String]) -> Void
    let pick: (String) -> Void

    @State private var scale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var pinch: CGFloat = 1
    @State private var drag: CGSize = .zero
    @State private var box: CGSize = .zero
    @State private var centered = false
    /// Whether any marks are drawn as a group at the current zoom, for the legend.
    @State private var crowded = false
    /// The floating strip's height, which covers the map's top too.
    @State private var stripHeight: CGFloat = 0
    /// He has panned or zoomed: the map stays where he put it when the parts over it change size.
    @State private var touched = false
    /// The parts over the map have all been measured; after that it doesn't move when they change size.
    @State private var framed = false

    private static let maxScale: CGFloat = 4
    /// Marks closer than this, in points, are drawn as one group.
    private static let spread: CGFloat = 36

    private var aspect: CGFloat {
        if let w = map.w, let h = map.h, w > 0, h > 0 { return CGFloat(w / h) }
        if let image, image.size.height > 0 { return image.size.width / image.size.height }
        return 1
    }

    var body: some View {
        if floating {
            GeometryReader { geo in mapLayer(geo.size) }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("map-canvas")
                .overlay(alignment: .top) {
                    strip
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { stripHeight = $0 }
                        .padding(.top, covered.top)
                }
                .onChange(of: [edge.top, edge.bottom]) { _, _ in
                    guard !framed else { return }
                    recenter(box)
                    framed = box != .zero && covered.top > 0 && stripHeight > 0 && covered.bottom > 0
                }
        } else {
            VStack(spacing: 0) {
                if style.lookKind == .rdr2 { strip }
                GeometryReader { geo in
                    mapLayer(geo.size)
                }
                .overlay { MapFrame().allowsHitTesting(false) }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("map-canvas")
                if style.lookKind != .rdr2 { strip }
            }
        }
    }

    /// How far down the map's top and up from its bottom other things sit over it.
    private var edge: (top: CGFloat, bottom: CGFloat) {
        floating ? (covered.top + stripHeight, covered.bottom) : (0, 0)
    }

    /// The legend and zoom buttons. The legend names every kind of mark showing, the group mark and the
    /// waypoint flag included.
    private var strip: some View {
        MapStrip(marks: marks, crowded: crowded, waypoint: waypoint.map { w in marks.contains { $0.id == w } } ?? false,
                 floating: floating) {
            zoom(by: $0)
        }
    }

    /// Where the picture sits in a box of this size at the current zoom and pan.
    private func layout(_ size: CGSize) -> (origin: CGPoint, shown: CGSize) {
        let s = clampScale(scale * pinch, size)
        let moved = CGSize(width: offset.width + drag.width, height: offset.height + drag.height)
        let o = clampOffset(moved, s, size)
        let c = cover(size)
        let shown = CGSize(width: c.width * s, height: c.height * s)
        let origin = CGPoint(x: (size.width - shown.width) / 2 + o.width, y: (size.height - shown.height) / 2 + o.height)
        return (origin, shown)
    }

    private func mapLayer(_ size: CGSize) -> some View {
        let l = layout(size)
        let groups = MapCluster.group(points: screenPoints(marks, l.shown), minDistance: Double(Self.spread),
                                      alone: Set([selected, waypoint].compactMap { $0 }))
        let lone = Set(groups.filter(\.isSingle).flatMap(\.ids))
        let crowds = groups.filter { !$0.isSingle }
        let deepest = clampScale(scale, size) >= Self.maxScale - 0.01
        let badges = badgePoints(crowds, lone: lone, l.origin, l.shown, size)
        let crowdIDs = Set(crowds.flatMap(\.ids))
        return ZStack {
            MapGround()
            MapPicture(image: image)
                .frame(width: l.shown.width, height: l.shown.height)
                .position(x: l.origin.x + l.shown.width / 2, y: l.origin.y + l.shown.height / 2)
                .accessibilityHidden(true)
            // Where each crowded mark really is, as a small dot; the count badge sits beside them.
            ForEach(marks.filter { crowdIDs.contains($0.id) }) { mark in
                MapClusterMark(count: 0, dot: true)
                    .position(pinPoint(mark, l.origin, l.shown))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            ForEach(Array(crowds.enumerated()), id: \.element.key) { i, group in
                clusterButton(group, index: i, deepest: deepest) { tapCluster(group, l.shown, size) }
                    .position(i < badges.count ? badges[i] : CGPoint(x: l.origin.x + CGFloat(group.x), y: l.origin.y + CGFloat(group.y)))
            }
            ForEach(marks.filter { lone.contains($0.id) }) { mark in
                pinButton(mark)
                    .position(pinPoint(mark, l.origin, l.shown))
                    .zIndex(mark.id == selected ? 1 : 0)
            }
            if let picked = marks.first(where: { $0.id == selected }) {
                let others = otherPoints(picked.id, lone: lone, crowdIDs: crowdIDs, badges: badges, l.origin, l.shown)
                MapNameTag(title: picked.entry.title)
                    .fixedSize()
                    .position(MapTagPlace.point(for: pinPoint(picked, l.origin, l.shown),
                                                width: MapNameTag.width(picked.entry.title), others: others, in: size))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    .zIndex(2)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipped()
        .contentShape(Rectangle())
        .gesture(SimultaneousGesture(panGesture(size), zoomGesture(size)))
        .onChange(of: crowds.isEmpty, initial: true) { _, none in crowded = !none }
        .onAppear { box = size; centerOnce(size) }
        .onChange(of: size) { _, new in box = new; centerOnce(new) }
    }

    private func pinButton(_ mark: MapMark) -> some View {
        let on = mark.id == selected
        return Button { pick(mark.id) } label: {
            MapPinMark(mark: mark, selected: on, waypoint: mark.id == waypoint)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(mark.entry.title)
        .accessibilityValue(stateWord(mark.entry.state))
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("pin-\(mark.id)")
    }

    private func stateWord(_ state: LogState) -> String { MapCrowdList.word(state) }

    private func clusterButton(_ group: MapCluster, index: Int, deepest: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            MapClusterMark(count: group.ids.count)
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("\(group.ids.count) quests here, " + (deepest ? "tap to list them" : "tap to zoom in"))
        .accessibilityIdentifier("map-cluster-\(index)")
    }

    /// Zooms in centred on the group, far enough that its marks come apart; at the closest zoom, lists them.
    private func tapCluster(_ group: MapCluster, _ shown: CGSize, _ size: CGSize) {
        Feedback.tap()
        touched = true
        let now = clampScale(scale, size)
        guard now < Self.maxScale - 0.01, shown.width > 0, shown.height > 0 else { crowd(group.ids); return }
        let gap = CGFloat(MapCluster.smallestGap(screenPoints(marks.filter { group.ids.contains($0.id) }, shown)))
        let need = Self.spread * 1.15 / max(gap, 0.5)
        let target = clampScale(now * max(2, need), size)
        withAnimation(Motion.calm) {
            bringToMiddle(CGFloat(group.x) / shown.width, CGFloat(group.y) / shown.height, scale: target, size)
        }
    }

    // MARK: Pan and zoom

    /// The picture's size at zoom 1: it covers the whole box.
    private func cover(_ size: CGSize) -> CGSize {
        guard size.width > 0, size.height > 0 else { return .zero }
        return size.width / size.height > aspect
            ? CGSize(width: size.width, height: size.width / aspect)
            : CGSize(width: size.height * aspect, height: size.height)
    }

    /// From the whole picture in view up to four times in.
    private func clampScale(_ s: CGFloat, _ size: CGSize) -> CGFloat {
        let c = cover(size)
        guard c.width > 0, c.height > 0 else { return 1 }
        let open = max(size.height - edge.top - edge.bottom, 1)
        let fit = min(size.width / c.width, open / c.height)
        return min(max(s, fit), Self.maxScale)
    }

    /// Never drag the picture away from the edges of its box. When parts of the screen cover the map's top or
    /// bottom, the picture can go that much further, so a mark at its edge can come out from under them.
    /// A picture shorter than the open part of the box stays in its middle.
    private func clampOffset(_ o: CGSize, _ s: CGFloat, _ size: CGSize) -> CGSize {
        let c = cover(size)
        let mx = max(0, (c.width * s - size.width) / 2)
        let spare = (c.height * s - size.height) / 2
        let hi = edge.top + spare, lo = -edge.bottom - spare
        let y = hi >= lo ? min(max(o.height, lo), hi) : (edge.top - edge.bottom) / 2
        return CGSize(width: min(max(o.width, -mx), mx), height: y)
    }

    private func panGesture(_ size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { drag = $0.translation; touched = true }
            .onEnded { v in
                let s = clampScale(scale, size)
                offset = clampOffset(CGSize(width: offset.width + v.translation.width,
                                            height: offset.height + v.translation.height), s, size)
                drag = .zero
            }
    }

    private func zoomGesture(_ size: CGSize) -> some Gesture {
        MagnifyGesture()
            .onChanged { pinch = $0.magnification; touched = true }
            .onEnded { v in
                scale = clampScale(scale * v.magnification, size)
                pinch = 1
                offset = clampOffset(offset, scale, size)
            }
    }

    private func zoom(by factor: CGFloat) {
        touched = true
        withAnimation(Motion.calm) {
            let ratio = clampScale(scale * factor, box) / max(scale, 0.01)
            scale = clampScale(scale * factor, box)
            offset = clampOffset(CGSize(width: offset.width * ratio, height: offset.height * ratio), scale, box)
        }
    }

    /// Brings the focused mark to the middle, once.
    private func centerOnce(_ size: CGSize) {
        guard !centered, size.width > 0, size.height > 0 else { return }
        centered = true
        recenter(size)
    }

    /// The focused mark to the middle of the open part of the map, or the picture's middle there. Again when
    /// the parts over the map change size, until he moves the map himself.
    private func recenter(_ size: CGSize) {
        guard !touched, size.width > 0, size.height > 0 else { return }
        guard let id = centerOn, let mark = marks.first(where: { $0.id == id }) else {
            offset = clampOffset(CGSize(width: 0, height: (edge.top - edge.bottom) / 2), clampScale(scale, size), size)
            return
        }
        bringToMiddle(CGFloat(mark.pin.x), CGFloat(mark.pin.y), scale: clampScale(centerZoom, size), size)
    }

    /// Zooms to this scale with the point (0 to 1 across and down the picture) in the middle, as near as the edges allow.
    private func bringToMiddle(_ x: CGFloat, _ y: CGFloat, scale s: CGFloat, _ size: CGSize) {
        let c = cover(size)
        scale = s
        offset = clampOffset(CGSize(width: -(x - 0.5) * c.width * s,
                                    height: -(y - 0.5) * c.height * s + (edge.top - edge.bottom) / 2), s, size)
    }
}
