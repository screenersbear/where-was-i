import SwiftUI
import UIKit

// The quest map's marks and picture in each game's own look (the boards' quest map mockups; the legend is in MapLegend.swift):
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

/// One mark on the map, drawn in the game's own style. Real maps are game pictures with place names printed
/// on them, so an unpicked mark covers as little as it can: a place is a small solid mark with a thin edge,
/// a rough area is only a thin dashed ring with a faint wash and a small number, so the map reads through it.
/// The picked mark is drawn large, ringed and named. The button round it keeps a 44 point target either way.
struct MapPinMark: View {
    @Environment(\.packStyle) private var style
    let mark: MapMark
    let selected: Bool
    let waypoint: Bool
    /// Full size and without the area ring, as in the list under the map.
    var full = false

    private var state: LogState { mark.entry.state }
    private var small: Bool { !selected && !full }

    var body: some View {
        face
            .background {
                if selected { halo.allowsHitTesting(false) }
            }
            .overlay(alignment: .topTrailing) {
                if waypoint {
                    Image(systemName: "flag.fill").font(.system(size: 12, weight: .bold)).foregroundStyle(Look.rdrRed)
                        .offset(x: 10, y: -12)
                }
            }
            .frame(width: 44, height: 44)
            .animation(Motion.calm, value: selected)
    }

    @ViewBuilder
    private var face: some View {
        if mark.pin.isArea && small {
            areaRing
        } else {
            icon
                .scaleEffect(selected ? 1.3 : (small ? 0.7 : 1))
                .background {
                    if mark.pin.isArea && selected {
                        Circle().stroke(MapInk.ring(style).opacity(0.8), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                            .frame(width: 58, height: 58)
                            .allowsHitTesting(false)
                    }
                }
        }
    }

    /// A rough area: a thin dashed ring on a faint wash, with a small number or mark in its own colour.
    /// A thin light (or dark) edge under the dashes keeps it readable on any part of a picture.
    private var areaRing: some View {
        let ink = areaInk
        return ZStack {
            Circle().fill(ink.opacity(0.14))
            Circle().stroke(areaHalo.opacity(0.55), lineWidth: 3)
            Circle().stroke(ink, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
            areaFace(ink)
                .shadow(color: areaHalo, radius: 0.8)
                .shadow(color: areaHalo, radius: 0.8)
        }
        .frame(width: 30, height: 30)
    }

    @ViewBuilder
    private func areaFace(_ ink: Color) -> some View {
        switch style.lookKind {
        case .rebirth:
            MapNumber(mark: mark, size: 10, ink: ink)
        case .lr:
            Rectangle().strokeBorder(ink, lineWidth: 1.2).frame(width: 8, height: 8).rotationEffect(.degrees(45))
        case .rdr2:
            Text(mark.entry.isStory ? String(mark.entry.title.prefix(1)).uppercased() : "?").font(RD.title(10)).foregroundStyle(ink)
        case .plain:
            Circle().fill(ink).frame(width: 6, height: 6)
        }
    }

    /// The area ring's colour, by look and by where it stands in the log.
    private var areaInk: Color {
        switch style.lookKind {
        case .lr: return state == .done || state == .later ? LR.dim : (mark.entry.isStory ? MapInk.gold : .white)
        case .rebirth: return state == .done ? MapInk.rbDone : state == .later ? MapInk.rbLater : RB.blue
        case .rdr2: return state == .done ? MapInk.rdDone : MapInk.rdBrown
        case .plain: return state == .done ? style.accent2 : state == .later ? style.dim : style.accent
        }
    }

    /// The edge under the area ring: dark under Lightning Returns' light lines, light under the others' dark ones.
    private var areaHalo: Color { style.lookKind == .lr ? .black : .white }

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

    /// Numbered circles: green with a tick when done, gold ring to do, grey when it opens later. A quest
    /// carries its number from the log; a story step or another tab's entry carries its kind's mark instead,
    /// since those count on their own and two pins would read the same.
    private var rebirthIcon: some View {
        let fill: Color = selected ? RB.blue : state == .done ? MapInk.rbDone : state == .later ? MapInk.rbLater : Color(hex: "#1A1A1A")
        let edge: Color = selected ? .white : state == .later || state == .done ? .white.opacity(0.8) : MapInk.rbGold
        return MapNumber(mark: mark, size: 13)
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
}

/// A Rebirth mark's face: the quest's number from the log, or a mark for its kind (the story's book, intel's
/// antenna) where a number would repeat another pin's.
struct MapNumber: View {
    let mark: MapMark
    let size: CGFloat
    var ink: Color = .white

    var body: some View {
        if mark.number == 0 {
            Image(systemName: mark.entry.isStory ? "book.fill" : RB.thumb(mark.entry.kind).icon)
                .font(.system(size: size - 1, weight: .bold)).foregroundStyle(ink)
                .accessibilityHidden(true)
        } else {
            Text("\(mark.number)").font(RB.font(size, "Bold")).foregroundStyle(ink)
        }
    }
}

/// The picked mark's name, on a plate so it reads over any part of the map. The map places it (above the
/// mark, or below when there's no room above) and keeps it inside the map's edges.
struct MapNameTag: View {
    @Environment(\.packStyle) private var style
    let title: String

    /// Roughly how wide the plate is, to keep it inside the map before it's drawn.
    static func width(_ title: String) -> CGFloat {
        let font = UIFont.systemFont(ofSize: 13, weight: .semibold)
        let text = (title as NSString).size(withAttributes: [.font: font]).width
        return min(text * 1.15 + 16, 300)
    }

    var body: some View {
        let font: Font = style.lookKind == .lr ? LR.wide(11, .semibold) : style.lookKind == .rdr2 ? RD.cond(13) : RB.font(12)
        Text(title).font(font).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7)
            .padding(.horizontal, 7).padding(.vertical, 3)
            .frame(maxWidth: 300)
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
