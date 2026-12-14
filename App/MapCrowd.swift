import SwiftUI

/// Marks too close to tell apart, drawn as one mark with how many there are, in the game's own style:
/// Lightning Returns' white-ringed black circle, Rebirth's gold-ringed round pin, Red Dead's yellow ring
/// on black, and a solid dot for the guide book. A second ring behind it shows it's a pile.
struct MapClusterMark: View {
    @Environment(\.packStyle) private var style
    let count: Int
    /// Just a small dot where one of the crowd's marks really is, beside the count badge.
    var dot = false

    var body: some View {
        if dot {
            Circle().fill(fill).overlay(Circle().strokeBorder(edge, lineWidth: 1.5)).frame(width: 9, height: 9)
        } else {
            badge
        }
    }

    private var badge: some View {
        ZStack {
            disc.offset(x: 3, y: -3).opacity(0.6)
            disc.overlay {
                Text(count > 99 ? "99+" : "\(count)").font(font).foregroundStyle(ink)
                    .lineLimit(1).minimumScaleFactor(0.6).padding(4)
            }
        }
        .frame(width: 44, height: 44)
        .contentShape(Rectangle())
    }

    private var disc: some View {
        Circle().fill(fill)
            .overlay(Circle().strokeBorder(edge, lineWidth: 2))
            .frame(width: 28, height: 28)
    }

    private var fill: Color {
        switch style.lookKind {
        case .lr: return Color.black.opacity(0.85)
        case .rebirth: return Color(hex: "#1A1A1A")
        case .rdr2: return Color(hex: "#1B1A19")
        case .plain: return style.ink
        }
    }

    private var edge: Color {
        switch style.lookKind {
        case .lr: return .white
        case .rebirth: return MapInk.rbGold
        case .rdr2: return MapInk.rdYellow
        case .plain: return style.panel
        }
    }

    private var ink: Color {
        switch style.lookKind {
        case .lr, .rebirth: return .white
        case .rdr2: return MapInk.rdYellow
        case .plain: return style.ground
        }
    }

    private var font: Font {
        switch style.lookKind {
        case .lr: return LR.wide(12, .bold)
        case .rebirth: return RB.font(14, "Bold")
        case .rdr2: return RD.title(15)
        case .plain: return .system(size: 14, weight: .heavy)
        }
    }
}

/// When marks still sit on top of each other at the closest zoom, the panel under the map lists them to
/// pick one, in the game's own panel. Picking one shows it on the map with its name and its usual panel.
struct MapCrowdList: View {
    @Environment(\.packStyle) private var style
    let marks: [MapMark]
    let pick: (String) -> Void
    let close: () -> Void

    static func word(_ state: LogState) -> String {
        switch state {
        case .done: return "Done"
        case .started: return "Started"
        case .open: return "Open now"
        case .later: return "Opens later"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text("\(marks.count) quests here").font(headFont).foregroundStyle(ink).lineLimit(1)
                Spacer(minLength: 6)
                Button { Feedback.tap(); close() } label: {
                    Text("Back to map").font(rowFont).foregroundStyle(ink)
                        .padding(.horizontal, 8).frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityIdentifier("map-crowd-close")
            }
            Text("They sit too close to tap on the map. Pick one.").font(noteFont).foregroundStyle(dim)
                .fixedSize(horizontal: false, vertical: true)
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(marks) { mark in row(mark) }
                }
            }
            .frame(height: min(CGFloat(marks.count) * 52, 208))
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ground)
        .padding(style.lookKind == .rebirth ? 10 : 0)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("map-crowd")
    }

    private func row(_ mark: MapMark) -> some View {
        Button { Feedback.tap(); pick(mark.id) } label: {
            HStack(spacing: 10) {
                MapPinMark(mark: mark, selected: false, waypoint: false, full: true)
                Text(mark.entry.title).font(rowFont).foregroundStyle(ink).lineLimit(2).multilineTextAlignment(.leading)
                Spacer(minLength: 6)
                Text(Self.word(mark.entry.state)).font(noteFont).foregroundStyle(dim).lineLimit(1)
            }
            .frame(minHeight: 52)
            .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(mark.entry.title)
        .accessibilityValue(Self.word(mark.entry.state))
        .accessibilityIdentifier("map-crowd-\(mark.id)")
    }

    private var ink: Color {
        switch style.lookKind {
        case .lr: return LR.row
        case .rebirth: return RB.ink
        case .rdr2: return RD.white
        case .plain: return style.ink
        }
    }

    private var dim: Color {
        switch style.lookKind {
        case .lr: return LR.dim
        case .rebirth: return RB.dim
        case .rdr2: return RD.dim
        case .plain: return style.dim
        }
    }

    private var rule: Color {
        switch style.lookKind {
        case .lr: return LR.silver.opacity(0.35)
        case .rebirth: return Color.black.opacity(0.1)
        case .rdr2: return RD.rule.opacity(0.5)
        case .plain: return style.ink.opacity(0.12)
        }
    }

    private var headFont: Font {
        switch style.lookKind {
        case .lr: return .custom("AvenirNext-HeavyItalic", size: 15)
        case .rebirth: return RB.font(16, "Bold")
        case .rdr2: return RD.title(18)
        case .plain: return style.title(20)
        }
    }

    private var rowFont: Font {
        switch style.lookKind {
        case .lr: return .custom("AvenirNext-Medium", size: 15)
        case .rebirth: return RB.font(15, "Medium")
        case .rdr2: return RD.cond(16, "Medium")
        case .plain: return .callout.weight(.semibold)
        }
    }

    private var noteFont: Font {
        switch style.lookKind {
        case .lr: return .custom("AvenirNext-Medium", size: 13)
        case .rebirth: return RB.font(13)
        case .rdr2: return RD.cond(14, "Medium")
        case .plain: return .footnote
        }
    }

    @ViewBuilder
    private var ground: some View {
        switch style.lookKind {
        case .lr: Color.black.opacity(0.55)
        case .rebirth: RoundedRectangle(cornerRadius: 8).fill(.white)
        case .rdr2: Color(hex: "#1B1A19").overlay(Rectangle().strokeBorder(RD.rule, lineWidth: 1).padding(3))
        case .plain: style.panel
        }
    }
}
