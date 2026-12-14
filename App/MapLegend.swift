import SwiftUI

/// The key to the marks, in the game's own words.
struct MapLegend: View {
    @Environment(\.packStyle) private var style
    let marks: [MapMark]
    /// Some marks are drawn as one group with a count: say what that mark means.
    var crowded = false
    /// The waypoint flag is on a mark.
    var waypoint = false

    var body: some View {
        let rough = marks.contains { $0.pin.isArea }
        // Items wrap onto a second line rather than running off the edge, so every word shows whole.
        LegendFlow(spacing: 10) {
            switch style.lookKind {
            case .lr:
                item("Main quest") { lrDiamond(MapInk.gold) }
                item("Side quest") { lrDiamond(Color.black.opacity(0.7)) }
                if marks.contains(where: { !$0.entry.isStory && $0.entry.kind != "side" }) {
                    item("Other") { Circle().strokeBorder(.white, lineWidth: 1.5).frame(width: 11, height: 11) }
                }
                if marks.contains(where: { $0.entry.state == .done }) {
                    item("Done") {
                        Image(systemName: "checkmark").font(.system(size: 10, weight: .heavy)).foregroundStyle(LR.teal)
                            .frame(width: 12, height: 12)
                    }
                }
            case .rebirth:
                if marks.contains(where: { $0.entry.isStory }) {
                    item("Story") {
                        Image(systemName: "book.fill").font(.system(size: 7, weight: .bold)).foregroundStyle(.white)
                            .frame(width: 13, height: 13).background(Circle().fill(Color(hex: "#1A1A1A")))
                    }
                }
                item("To do") { dot(Color(hex: "#1A1A1A"), MapInk.rbGold) }
                item("Complete") { dot(MapInk.rbDone, .white) }
                item("Opens later") { dot(MapInk.rbLater, .white) }
            case .rdr2:
                item("Mission") { dot(MapInk.rdYellow, .black) }
                item("Stranger") { dot(.white, .black) }
                item("Done") { dot(MapInk.rdDone, .black) }
            case .plain:
                item("Started") { dot(style.accent, style.ink) }
                item("Open now") { dot(style.panel, style.accent) }
                item("Later") { dot(style.dim.opacity(0.5), style.ink) }
                item("Done") { dot(style.accent2, style.ink) }
            }
            if rough {
                item("Roughly here") {
                    Circle().stroke(roughInk, style: StrokeStyle(lineWidth: 1.5, dash: [3, 2])).frame(width: 13, height: 13)
                }
            }
            if crowded {
                item("Several here") { groupMark }
            }
            if waypoint {
                item("Waypoint") {
                    Image(systemName: "flag.fill").font(.system(size: 10, weight: .bold)).foregroundStyle(Look.rdrRed)
                        .frame(width: 12, height: 12)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("map-legend")
    }

    private func item<Mark: View>(_ text: String, @ViewBuilder mark: () -> Mark) -> some View {
        HStack(spacing: 5) {
            mark()
            Text(style.lookKind == .rdr2 ? text.uppercased() : text).font(font).foregroundStyle(ink).fixedSize()
        }
        .padding(.horizontal, style.lookKind == .rebirth ? 8 : 0).padding(.vertical, style.lookKind == .rebirth ? 4 : 0)
        .background { if style.lookKind == .rebirth { Capsule().fill(.white.opacity(0.92)) } }
    }

    /// The dashed ring's colour on the strip. Red Dead's map brown would vanish on its black strip, so it
    /// takes the parchment tan there.
    private var roughInk: Color { style.lookKind == .rdr2 ? MapInk.parchment : MapInk.ring(style) }

    /// A small copy of the group mark: a ringed disc with a count, in the same colours as on the map.
    private var groupMark: some View {
        let look: (fill: Color, edge: Color, ink: Color)
        switch style.lookKind {
        case .lr: look = (Color.black.opacity(0.85), .white, .white)
        case .rebirth: look = (Color(hex: "#1A1A1A"), MapInk.rbGold, .white)
        case .rdr2: look = (Color(hex: "#1B1A19"), MapInk.rdYellow, MapInk.rdYellow)
        case .plain: look = (style.ink, style.panel, style.ground)
        }
        return Text("2").font(.system(size: 8, weight: .heavy)).foregroundStyle(look.ink)
            .frame(width: 15, height: 15)
            .background(Circle().fill(look.fill))
            .overlay(Circle().strokeBorder(look.edge, lineWidth: 1.2))
    }

    private func lrDiamond(_ fill: Color) -> some View {
        ZStack { Rectangle().fill(fill); Rectangle().strokeBorder(.white, lineWidth: 1.2) }
            .frame(width: 9, height: 9).rotationEffect(.degrees(45))
    }

    private func dot(_ fill: Color, _ edge: Color) -> some View {
        Circle().fill(fill).overlay(Circle().strokeBorder(edge, lineWidth: 1.5)).frame(width: 12, height: 12)
    }

    private var font: Font {
        switch style.lookKind {
        case .lr: return LR.wide(10, .semibold)
        case .rebirth: return RB.font(12)
        case .rdr2: return RD.cond(13)
        case .plain: return .footnote.weight(.medium)
        }
    }

    private var ink: Color {
        switch style.lookKind {
        case .lr: return LR.row
        case .rebirth: return RB.ink
        case .rdr2: return RD.white
        case .plain: return style.ink
        }
    }
}

/// Lays the legend's items in a row and starts a new row when the next one wouldn't fit, so no word is cut.
/// It never asks for more width than it's offered, and is only as wide as its widest row.
struct LegendFlow: Layout {
    var spacing: CGFloat = 10
    var rowSpacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let limit = proposal.width.map { $0.isFinite ? $0 : CGFloat.greatestFiniteMagnitude } ?? CGFloat.greatestFiniteMagnitude
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0, widest: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > 0 && x + s.width > limit { x = 0; y += row + rowSpacing; row = 0 }
            widest = max(widest, x + s.width)
            x += s.width + spacing
            row = max(row, s.height)
        }
        return CGSize(width: widest, height: y + row)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, row: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > bounds.minX && x + s.width > bounds.maxX { x = bounds.minX; y += row + rowSpacing; row = 0 }
            v.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
            x += s.width + spacing
            row = max(row, s.height)
        }
    }
}
