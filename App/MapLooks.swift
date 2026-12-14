import SwiftUI
import UIKit

// The quest map's marks, picture and legend in each game's own look (the boards' quest map mockups):
// Lightning Returns' diamonds on line art over the dark checker, Rebirth's numbered round pins,
// Red Dead's yellow mission and "?" stranger marks on parchment, and a plain version for the guide book.

enum MapInk {
    static let gold = Color(hex: "#E8CB6A")
    static let rbGold = Color(hex: "#E2B44C")
    static let rbDone = Color(hex: "#176703")
    static let rbLater = Color(hex: "#7D8085")
    static let rdYellow = Color(hex: "#E8B923")
    static let rdDone = Color(hex: "#6F6A61")
    static let parchment = Color(hex: "#D9C29A")
    static let rdBrown = Color(hex: "#3A2A1A")

    /// The faint ring round a mark that's only roughly placed.
    static func ring(_ style: PackStyle) -> Color {
        switch style.lookKind {
        case .lr: return LR.teal
        case .rebirth: return RB.blue
        case .rdr2: return rdBrown
        case .plain: return style.accent
        }
    }
}

/// One mark on the map, drawn in the game's own style. Selection makes it bigger, ringed and named.
struct MapPinMark: View {
    @Environment(\.packStyle) private var style
    let mark: MapMark
    let selected: Bool
    let waypoint: Bool

    private var state: LogState { mark.entry.state }

    var body: some View {
        icon
            .scaleEffect(selected ? 1.3 : (mark.pin.isArea ? 0.85 : 1))
            .background {
                if selected { halo.allowsHitTesting(false) }
            }
            .background {
                if mark.pin.isArea {
                    Circle().fill(MapInk.ring(style).opacity(0.14))
                        .overlay(Circle().stroke(MapInk.ring(style).opacity(0.55), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])))
                        .frame(width: 76, height: 76)
                        .allowsHitTesting(false)
                }
            }
            .overlay(alignment: .topTrailing) {
                if waypoint {
                    Image(systemName: "flag.fill").font(.system(size: 12, weight: .bold)).foregroundStyle(Look.rdrRed)
                        .offset(x: 10, y: -12)
                }
            }
            .frame(width: 44, height: 44)
            .overlay(alignment: .top) {
                if selected { nameTag.fixedSize().offset(y: -26).allowsHitTesting(false) }
            }
            .animation(Motion.calm, value: selected)
    }

    @ViewBuilder
    private var icon: some View {
        switch style.lookKind {
        case .lr: lrIcon
        case .rebirth: rebirthIcon
        case .rdr2: rdrIcon
        case .plain: plainIcon
        }
    }

    /// Diamonds: gold for the main story, white outline for side quests, a small circle for other kinds.
    private var lrIcon: some View {
        let faded = state == .done || state == .later
        return Group {
            if mark.entry.isStory || mark.entry.kind == "side" {
                ZStack {
                    Rectangle().fill(mark.entry.isStory ? MapInk.gold : Color.black.opacity(0.7))
                    Rectangle().strokeBorder(.white, lineWidth: 1.5)
                }
                .frame(width: 15, height: 15).rotationEffect(.degrees(45))
            } else {
                Circle().fill(Color.black.opacity(0.7)).overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
                    .frame(width: 14, height: 14)
            }
        }
        .opacity(faded ? 0.5 : 1)
        .overlay(alignment: .bottomTrailing) {
            if state == .done {
                Image(systemName: "checkmark").font(.system(size: 9, weight: .heavy)).foregroundStyle(LR.teal).offset(x: 9, y: 6)
            }
        }
    }

    /// Numbered circles: green with a tick when done, gold ring to do, grey when it opens later.
    private var rebirthIcon: some View {
        let fill: Color = selected ? RB.blue : state == .done ? MapInk.rbDone : state == .later ? MapInk.rbLater : Color(hex: "#1A1A1A")
        let edge: Color = selected ? .white : state == .later || state == .done ? .white.opacity(0.8) : MapInk.rbGold
        return Text("\(mark.number)").font(RB.font(13, "Bold")).foregroundStyle(.white)
            .frame(width: 28, height: 28)
            .background(Circle().fill(fill))
            .overlay(Circle().strokeBorder(edge, lineWidth: state == .started || selected ? 3 : 2))
            .overlay(alignment: .bottomTrailing) {
                if state == .done {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 12)).foregroundStyle(.white, Look.rebirthGlow)
                        .offset(x: 4, y: 3)
                }
            }
    }

    /// Yellow mission marks with a letter, white "?" for strangers, grey ticks when done.
    private var rdrIcon: some View {
        let letter = mark.entry.isStory ? String(mark.entry.title.prefix(1)).uppercased() : "?"
        let fill: Color = state == .done ? MapInk.rdDone : mark.entry.isStory ? MapInk.rdYellow : .white
        return ZStack {
            Circle().fill(fill)
            Circle().strokeBorder(Color.black.opacity(0.85), lineWidth: 1.5)
            if state == .done {
                Image(systemName: "checkmark").font(.system(size: 11, weight: .heavy)).foregroundStyle(.white)
            } else {
                Text(letter).font(RD.title(14)).foregroundStyle(.black)
            }
        }
        .frame(width: 26, height: 26)
        .opacity(state == .later ? 0.55 : 1)
    }

    private var plainIcon: some View {
        let fill: Color = state == .done ? style.accent2 : state == .started ? style.accent : state == .open ? style.panel : style.dim.opacity(0.5)
        return ZStack {
            Circle().fill(fill)
            Circle().strokeBorder(state == .open ? style.accent : style.ink.opacity(0.8), lineWidth: state == .open ? 3 : 1.5)
            if state == .done {
                Image(systemName: "checkmark").font(.system(size: 10, weight: .heavy)).foregroundStyle(style.ground)
            }
        }
        .frame(width: 22, height: 22)
    }

    @ViewBuilder
    private var halo: some View {
        switch style.lookKind {
        case .lr: Circle().stroke(LR.teal, lineWidth: 2).frame(width: 40, height: 40).shadow(color: LR.teal.opacity(0.8), radius: 6)
        case .rebirth: Circle().fill(RB.glow.opacity(0.45)).frame(width: 48, height: 48)
        case .rdr2: Circle().fill(MapInk.rdYellow.opacity(0.45)).frame(width: 54, height: 54).blur(radius: 6)
        case .plain: Circle().stroke(style.ink, lineWidth: 3).frame(width: 38, height: 38)
        }
    }

    /// The picked mark's name beside it, on a plate so it reads over any part of the map.
    private var nameTag: some View {
        let font: Font = style.lookKind == .lr ? LR.wide(11, .semibold) : style.lookKind == .rdr2 ? RD.cond(13) : RB.font(12)
        return Text(mark.entry.title).font(font).foregroundStyle(.white).lineLimit(1)
            .padding(.horizontal, 7).padding(.vertical, 3)
            .background(style.lookKind == .rebirth ? AnyShapeStyle(Color(hex: "#1A1A1A")) : AnyShapeStyle(Color.black.opacity(0.85)))
    }
}

/// The map picture, toned for the game: line art on the checker, as it is, or parchment.
struct MapPicture: View {
    @Environment(\.packStyle) private var style
    let image: UIImage?

    var body: some View {
        if let image {
            let base = Image(uiImage: image).resizable().interpolation(.medium)
            switch style.lookKind {
            case .lr:
                // Line art stays light on the dark ground; a filled picture is turned into line art.
                if image.hasNoClearParts { base.grayscale(1).colorInvert().opacity(0.6) } else { base.grayscale(1).opacity(0.9) }
            case .rdr2:
                base.grayscale(1).colorMultiply(MapInk.parchment)
            default:
                base
            }
        } else {
            Text("This map's picture isn't in the pack yet.").font(.footnote).foregroundStyle(style.dim)
                .multilineTextAlignment(.center).padding(20)
        }
    }
}

/// What's under the picture where it doesn't reach: the checker, frosted grey, parchment or the page.
struct MapGround: View {
    @Environment(\.packStyle) private var style

    var body: some View {
        switch style.lookKind {
        case .lr: Color.black.opacity(0.35)
        case .rebirth: RB.frost
        case .rdr2: MapInk.parchment.opacity(0.85)
        case .plain: style.panel
        }
    }
}

extension UIImage {
    /// No see-through parts: a filled picture rather than line art on a clear ground.
    var hasNoClearParts: Bool {
        guard let info = cgImage?.alphaInfo else { return true }
        return info == .none || info == .noneSkipLast || info == .noneSkipFirst
    }
}

/// The key to the marks, in the game's own words.
struct MapLegend: View {
    @Environment(\.packStyle) private var style
    let marks: [MapMark]

    var body: some View {
        let rough = marks.contains { $0.pin.isArea }
        HStack(spacing: 12) {
            switch style.lookKind {
            case .lr:
                item("Main quest") { lrDiamond(MapInk.gold) }
                item("Side quest") { lrDiamond(Color.black.opacity(0.7)) }
                if marks.contains(where: { !$0.entry.isStory && $0.entry.kind != "side" }) {
                    item("Other") { Circle().strokeBorder(.white, lineWidth: 1.5).frame(width: 11, height: 11) }
                }
            case .rebirth:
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
                    Circle().stroke(MapInk.ring(style), style: StrokeStyle(lineWidth: 1.5, dash: [3, 2])).frame(width: 13, height: 13)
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
