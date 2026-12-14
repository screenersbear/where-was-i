import SwiftUI

// The shared page parts (Card, Eyebrow, PackButton) in each game's own menu grammar, so full quest pages,
// boss pages and the how-it-works page read like the game's menus too, not the plain guide book in its colours.

enum LookText {
    /// A section head: wide italic capitals in Lightning Returns, Avenir capitals in Rebirth, Futura in Red Dead.
    static func headFont(_ style: PackStyle) -> Font {
        switch style.lookKind {
        case .lr: return LR.wide(11)
        case .rebirth: return RB.font(12, "Bold")
        case .rdr2: return .custom("Futura-CondensedExtraBold", size: 14)
        case .plain: return .system(size: 11, weight: .bold)
        }
    }

    static func headInk(_ style: PackStyle) -> Color {
        switch style.lookKind {
        case .lr: return LR.silver
        case .rebirth: return RB.ink
        case .rdr2: return RD.white
        case .plain: return style.accent
        }
    }
}

/// A panel in the game's grammar: Lightning Returns' black bar that fades to the right under a kinked
/// silver rail, Rebirth's white card, Red Dead's dark plate inside a double-line frame.
struct LookPanel<Content: View>: View {
    @Environment(\.packStyle) private var style
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { ground }
    }

    @ViewBuilder
    private var ground: some View {
        switch style.lookKind {
        case .lr:
            LinearGradient(colors: [.black.opacity(0.82), .black.opacity(0.55)], startPoint: .leading, endPoint: .trailing)
                .overlay(alignment: .top) { KinkRail(at: 0.7).stroke(LR.silver.opacity(0.7), lineWidth: 1).frame(height: 6) }
        case .rebirth:
            RoundedRectangle(cornerRadius: 8).fill(Color(hex: "#F4F4F4"))
                .shadow(color: .black.opacity(0.12), radius: 3, y: 1)
        default:
            Rectangle().fill(Color(hex: "#1B1A19"))
                .overlay(Rectangle().strokeBorder(RD.rule, lineWidth: 1).padding(3))
                .overlay(Rectangle().strokeBorder(RD.rule.opacity(0.5), lineWidth: 1).padding(6))
        }
    }
}

/// A two- or three-way switch's face in the game's grammar: Lightning Returns' slanted bar with a teal
/// edge, Rebirth's black pill with the green glow, Red Dead's grey bar with the red outline on the one picked.
struct LookTabFace: View {
    @Environment(\.packStyle) private var style
    let label: String
    let on: Bool

    var body: some View {
        Text(label.uppercased()).font(font).tracking(1)
            .lineLimit(1).minimumScaleFactor(0.75)
            .foregroundStyle(ink)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background { face }
            .contentShape(Rectangle())
    }

    private var font: Font {
        switch style.lookKind {
        case .lr: return LR.wide(11)
        case .rdr2: return .custom("Futura-CondensedExtraBold", size: 14)
        default: return RB.font(13, "Bold")
        }
    }

    private var ink: Color {
        switch style.lookKind {
        case .lr: return on ? .white : LR.dim
        case .rdr2: return on ? RD.white : RD.dim
        default: return on ? .white : Color(hex: "#D8D9DA")
        }
    }

    @ViewBuilder
    private var face: some View {
        switch style.lookKind {
        case .lr:
            SlantBar().fill(.black.opacity(on ? 0.9 : 0.45))
                .overlay(SlantBar().stroke(on ? LR.teal : LR.edge, lineWidth: 1))
        case .rebirth:
            Capsule().fill(RB.pill.opacity(on ? 1 : 0.7))
                .overlay(Capsule().strokeBorder(on ? Look.rebirthGlow : .clear, lineWidth: 2))
                .shadow(color: on ? Look.rebirthGlow.opacity(0.6) : .clear, radius: 5)
        default:
            Rectangle().fill(RD.bar.opacity(on ? 1 : 0.6))
                .overlay(Rectangle().strokeBorder(on ? Look.rdrRed : .white.opacity(0.15), lineWidth: on ? 2.5 : 1))
        }
    }
}
