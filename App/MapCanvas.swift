import SwiftUI
import UIKit

/// The map itself: the picture filling its box, pannable and pinch-zoomable, with the marks on top.
/// Marks keep their size at any zoom, so they stay easy to tap. The legend and the zoom buttons sit
/// in a strip outside the map (above it in Red Dead, under it elsewhere), never over it.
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
    let pick: (String) -> Void

    @State private var scale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var pinch: CGFloat = 1
    @State private var drag: CGSize = .zero
    @State private var box: CGSize = .zero
    @State private var centered = false

    private static let maxScale: CGFloat = 4

    private var aspect: CGFloat {
        if let w = map.w, let h = map.h, w > 0, h > 0 { return CGFloat(w / h) }
        if let image, image.size.height > 0 { return image.size.width / image.size.height }
        return 1
    }

    var body: some View {
        VStack(spacing: 0) {
            if style.lookKind == .rdr2 { strip }
            GeometryReader { geo in
                mapLayer(geo.size)
            }
            .overlay { mapFrame.allowsHitTesting(false) }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("map-canvas")
            if style.lookKind != .rdr2 { strip }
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
        return ZStack {
            MapGround()
            MapPicture(image: image)
                .frame(width: l.shown.width, height: l.shown.height)
                .position(x: l.origin.x + l.shown.width / 2, y: l.origin.y + l.shown.height / 2)
                .accessibilityHidden(true)
            ForEach(marks) { mark in
                pinButton(mark)
                    .position(pinPoint(mark, l.origin, l.shown))
                    .zIndex(mark.id == selected ? 1 : 0)
            }
            if let picked = marks.first(where: { $0.id == selected }) {
                MapNameTag(title: picked.entry.title)
                    .fixedSize()
                    .position(tagPoint(picked, l, size))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    .zIndex(2)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipped()
        .contentShape(Rectangle())
        .gesture(SimultaneousGesture(panGesture(size), zoomGesture(size)))
        .onAppear { box = size; centerOnce(size) }
        .onChange(of: size) { _, new in box = new; centerOnce(new) }
    }

    private func pinPoint(_ mark: MapMark, _ origin: CGPoint, _ shown: CGSize) -> CGPoint {
        CGPoint(x: origin.x + CGFloat(mark.pin.x) * shown.width, y: origin.y + CGFloat(mark.pin.y) * shown.height)
    }

    /// Where the picked mark's name goes: above the mark, clear of it and its tick, or below it when the
    /// top edge is too close; slid sideways and up or down so the whole plate stays inside the map.
    private func tagPoint(_ mark: MapMark, _ l: (origin: CGPoint, shown: CGSize), _ size: CGSize) -> CGPoint {
        let p = pinPoint(mark, l.origin, l.shown)
        let half: CGFloat = 11, clear: CGFloat = 30
        let width = MapNameTag.width(mark.entry.title)
        var y = p.y - clear - half
        if y - half < 4 { y = p.y + clear + half }
        y = min(max(y, half + 4), max(half + 4, size.height - half - 4))
        let x = min(max(p.x, width / 2 + 4), max(width / 2 + 4, size.width - width / 2 - 4))
        return CGPoint(x: x, y: y)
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

    private func stateWord(_ state: LogState) -> String {
        switch state {
        case .done: return "Done"
        case .started: return "Started"
        case .open: return "Open now"
        case .later: return "Opens later"
        }
    }

    /// The legend on one side, wrapping onto a second line when it needs to, zoom buttons on the other.
    private var strip: some View {
        HStack(spacing: 8) {
            MapLegend(marks: marks).padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
            zoomButton("minus.magnifyingglass", label: "Zoom out", id: "map-zoom-out") { zoom(by: 1 / 1.6) }
            zoomButton("plus.magnifyingglass", label: "Zoom in", id: "map-zoom-in") { zoom(by: 1.6) }
        }
        .padding(.horizontal, 12)
        .background(stripGround)
    }

    private func zoomButton(_ icon: String, label: String, id: String, action: @escaping () -> Void) -> some View {
        Button { Feedback.tap(); action() } label: {
            Image(systemName: icon).font(.system(size: 17, weight: .semibold)).foregroundStyle(stripInk)
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }

    private var stripInk: Color {
        switch style.lookKind {
        case .lr: return LR.row
        case .rebirth: return RB.ink
        case .rdr2: return RD.white
        case .plain: return style.ink
        }
    }

    @ViewBuilder
    private var stripGround: some View {
        switch style.lookKind {
        case .lr: Color.black.opacity(0.55)
        case .rebirth: RB.panel.opacity(0.7)
        case .rdr2: Color(hex: "#1B1A19")
        case .plain: style.panel.opacity(0.6)
        }
    }

    /// Red Dead's map sits in a double-line frame; the others get a thin rule top and bottom.
    @ViewBuilder
    private var mapFrame: some View {
        switch style.lookKind {
        case .rdr2:
            Rectangle().strokeBorder(MapInk.rdBrown, lineWidth: 2)
                .overlay(Rectangle().strokeBorder(MapInk.rdBrown.opacity(0.5), lineWidth: 1).padding(5))
        case .lr:
            VStack { Rectangle().fill(LR.silver.opacity(0.5)).frame(height: 1); Spacer(); Rectangle().fill(LR.silver.opacity(0.5)).frame(height: 1) }
        default:
            Rectangle().strokeBorder(style.ink.opacity(0.15), lineWidth: 1)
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
        let fit = min(size.width / c.width, size.height / c.height)
        return min(max(s, fit), Self.maxScale)
    }

    /// Never drag the picture away from the edges of its box.
    private func clampOffset(_ o: CGSize, _ s: CGFloat, _ size: CGSize) -> CGSize {
        let c = cover(size)
        let mx = max(0, (c.width * s - size.width) / 2), my = max(0, (c.height * s - size.height) / 2)
        return CGSize(width: min(max(o.width, -mx), mx), height: min(max(o.height, -my), my))
    }

    private func panGesture(_ size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { drag = $0.translation }
            .onEnded { v in
                let s = clampScale(scale, size)
                offset = clampOffset(CGSize(width: offset.width + v.translation.width,
                                            height: offset.height + v.translation.height), s, size)
                drag = .zero
            }
    }

    private func zoomGesture(_ size: CGSize) -> some Gesture {
        MagnifyGesture()
            .onChanged { pinch = $0.magnification }
            .onEnded { v in
                scale = clampScale(scale * v.magnification, size)
                pinch = 1
                offset = clampOffset(offset, scale, size)
            }
    }

    private func zoom(by factor: CGFloat) {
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
        guard let id = centerOn, let mark = marks.first(where: { $0.id == id }) else { return }
        let s = clampScale(centerZoom, size)
        let c = cover(size)
        scale = s
        offset = clampOffset(CGSize(width: -(CGFloat(mark.pin.x) - 0.5) * c.width * s,
                                    height: -(CGFloat(mark.pin.y) - 0.5) * c.height * s), s, size)
    }
}
