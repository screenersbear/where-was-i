import SwiftUI

/// Each game's own menu look, from the reference screenshots (refs/STYLE.md in the private packs repo):
/// - "lr": Lightning Returns. Navy-black checkerboard, black row bars that fade out with a slanted end,
///   thin silver rules, wide italic capitals, a white pointing hand on the quest you're on, olive "new" tags.
/// - "rebirth": Final Fantasy VII Rebirth. Frosted light grey, a black angled tab bar with a glowing
///   active tab, white cards with number circles, royal-blue selection with a diamond, green and red pills.
/// - "rdr2": Red Dead Redemption 2. Grainy near-black, white condensed capitals, grey mission bars,
///   a deep red outline on what you're on, red ticks for done.
/// Packs without a look keep the plain guide-book style.
enum Look: String {
    case plain, lr, rebirth, rdr2

    /// Red Dead's deep journal red, for outlines and the tab underline (text keeps the brighter accent2 for contrast).
    static let rdrRed = Color(hex: "#B3322E")
    /// Rebirth's green glow on the tab you're on.
    static let rebirthGlow = Color(hex: "#5FCB7E")
}

extension PackStyle {
    var lookKind: Look { Look(rawValue: look ?? "") ?? .plain }

    /// A log entry's title in the game's own lettering.
    func rowTitle(_ size: CGFloat) -> Font {
        switch lookKind {
        case .lr: return .system(size: size - 1, weight: .semibold).width(.expanded).italic()
        case .rdr2: return .system(size: size + 1, weight: .bold).width(.condensed)
        case .rebirth: return .system(size: size, weight: .semibold)
        case .plain: return title(size)
        }
    }

    var capsTitles: Bool { lookKind == .lr || lookKind == .rdr2 }
}

/// What's drawn behind every page of a game.
struct LookBackdrop: View {
    @Environment(\.packStyle) private var style

    var body: some View {
        switch style.lookKind {
        case .lr:
            Canvas { ctx, size in
                let cell: CGFloat = 22
                for row in 0...Int(size.height / cell) {
                    for col in 0...Int(size.width / cell) where (row + col) % 2 == 0 {
                        ctx.fill(Path(CGRect(x: CGFloat(col) * cell, y: CGFloat(row) * cell, width: cell, height: cell)),
                                 with: .color(Color(hex: "#0C141E")))
                    }
                }
                var lines = Path()   // thin silver rules that step at 45 degrees, like the menu frames
                for y in stride(from: CGFloat(140), to: size.height, by: 260) {
                    lines.move(to: CGPoint(x: 0, y: y))
                    lines.addLine(to: CGPoint(x: size.width * 0.55, y: y))
                    lines.addLine(to: CGPoint(x: size.width * 0.55 + 30, y: y + 30))
                    lines.addLine(to: CGPoint(x: size.width, y: y + 30))
                }
                ctx.stroke(lines, with: .color(Color(hex: "#D9D9D4").opacity(0.12)), lineWidth: 1)
            }
        case .rdr2:
            Canvas { ctx, size in
                var seed: UInt64 = 7
                func next() -> CGFloat { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return CGFloat(seed >> 40) / CGFloat(1 << 24) }
                for _ in 0..<Int(size.width * size.height / 90) {
                    let r = CGRect(x: next() * size.width, y: next() * size.height, width: 1, height: 1)
                    ctx.fill(Path(r), with: .color(.white.opacity(0.03 + next() * 0.04)))
                }
            }
        case .rebirth:
            // A green wash from the left (the Quests tab's colour), a blue haze at the right and faint rings.
            ZStack {
                LinearGradient(colors: [Color(hex: "#43844C").opacity(0.35), .clear], startPoint: .leading, endPoint: .center)
                LinearGradient(colors: [.clear, Color(hex: "#6096BB").opacity(0.3)], startPoint: .center, endPoint: .trailing)
                MotifShape(kind: "rings").stroke(.white.opacity(0.35), lineWidth: 1)
                    .frame(width: 420, height: 420).offset(x: 120, y: -40)
            }
        case .plain:
            Color.clear
        }
    }
}

/// A bar that ends on a slant, like Lightning Returns' menu rows.
struct SlantBar: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: r.minX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX - r.height * 0.5, y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
            p.closeSubpath()
        }
    }
}

/// Rebirth's angled tab.
struct AngledTab: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            let cut = min(10, r.height * 0.3)
            p.move(to: CGPoint(x: r.minX + cut, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX - cut, y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
            p.closeSubpath()
        }
    }
}

/// The ground under one log entry: its bar, card or plain rule.
struct LookRowBackground: View {
    @Environment(\.packStyle) private var style
    let state: LogState

    var body: some View {
        switch style.lookKind {
        case .lr:
            SlantBar().fill(LinearGradient(colors: [.black.opacity(state == .started ? 0.85 : 0.6), .black.opacity(0)],
                                           startPoint: .leading, endPoint: .trailing))
                .overlay(alignment: .bottom) { Rectangle().fill(Color(hex: "#D9D9D4").opacity(0.25)).frame(height: 1) }
        case .rebirth:
            RoundedRectangle(cornerRadius: 6)
                .fill(style.panel.opacity(state == .later ? 0.5 : 0.92))
                .overlay(RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(state == .started ? style.accent : .black.opacity(0.08), lineWidth: state == .started ? 2 : 1))
                .shadow(color: state == .started ? Color(hex: "#6B9CC5").opacity(0.7) : .clear, radius: 4)
        case .rdr2:
            Rectangle().fill(Color(hex: "#363536").opacity(state == .later ? 0.35 : 0.7))
                .overlay(Rectangle().strokeBorder(state == .started ? Look.rdrRed : .clear, lineWidth: 2))
        case .plain:
            Color.clear
        }
    }
}

/// What sits at the left of an entry: the pointing hand, a diamond, a tick, or the plain coloured rule.
struct LookMarker: View {
    @Environment(\.packStyle) private var style
    let state: LogState
    let plainRule: Color

    var body: some View {
        switch style.lookKind {
        case .lr:
            Image(systemName: state == .started ? "hand.point.right.fill" : "circle.fill")
                .font(.system(size: state == .started ? 16 : 5))
                .foregroundStyle(state == .started ? .white : Color(hex: "#ACE4E1").opacity(state == .open ? 0.9 : 0.3))
                .frame(width: 22, height: 34)
        case .rebirth:
            ZStack {
                switch state {
                case .started: Image(systemName: "diamond.fill").font(.system(size: 13)).foregroundStyle(style.accent)
                case .done: Image(systemName: "checkmark.circle.fill").font(.system(size: 18)).foregroundStyle(Color(hex: "#176703"))
                case .open: Circle().strokeBorder(style.ink.opacity(0.55), lineWidth: 1.5)
                case .later: Circle().strokeBorder(style.dim.opacity(0.4), lineWidth: 1)
                }
            }
            .frame(width: 24, height: 24).padding(.top, 4)
        case .rdr2:
            Image(systemName: state == .done ? "checkmark" : state == .started ? "star.fill" : "square")
                .font(.system(size: state == .open ? 10 : 13, weight: .heavy))
                .foregroundStyle(state == .done || state == .started ? style.accent2 : style.dim)
                .frame(width: 20, height: 34)
        case .plain:
            Rectangle().fill(plainRule).frame(width: 3).frame(minHeight: 34)
        }
    }
}

/// The small word beside a title: started, done, or (in Rebirth) the green and red pills.
struct LookTag: View {
    @Environment(\.packStyle) private var style
    let state: LogState
    let isStory: Bool

    var body: some View {
        switch (style.lookKind, state) {
        case (.lr, .started):
            pill(isStory ? "ON IT" : "STARTED", fg: Color(hex: "#EDE8B6"), bg: Color(hex: "#625E30"),
                 border: Color(hex: "#EDE8B6"))
        case (.rebirth, .started):
            pill("IN PROGRESS", fg: .white, bg: Color(hex: "#0B3693"), border: Color(hex: "#6B9CC5"))
        case (.rebirth, .done):
            pill("COMPLETE", fg: .white, bg: Color(hex: "#176703"), border: .clear)
        case (.rdr2, .started):
            pill(isStory ? "ACTIVE" : "STARTED", fg: style.ink, bg: .clear, border: style.accent2)
        case (_, .started):
            pill(isStory ? "ON IT" : "STARTED", fg: style.ground, bg: style.accent, border: .clear)
        case (_, .done):
            if style.lookKind == .rdr2 { EmptyView() } else {
                Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(style.accent)
                    .accessibilityLabel("Done")
            }
        default:
            EmptyView()
        }
    }

    private func pill(_ text: String, fg: Color, bg: Color, border: Color) -> some View {
        Text(text).font(.system(size: 9, weight: .bold)).tracking(1.1).foregroundStyle(fg)
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(bg, in: Capsule())
            .overlay(Capsule().strokeBorder(border, lineWidth: 1))
            .fixedSize()
    }
}

/// One tab of the log's tab strip, in the game's own style.
struct LookTabLabel: View {
    @Environment(\.packStyle) private var style
    let text: String
    let on: Bool
    let small: Bool

    var body: some View {
        let label = small ? text : text.uppercased()
        switch style.lookKind {
        case .lr:
            Text(label).font(.system(size: small ? 14 : 13, weight: .semibold).width(.expanded).italic())
                .padding(.horizontal, 14).frame(minHeight: 44)
                .foregroundStyle(on ? .white : style.dim)
                .background(on ? AnyShapeStyle(LinearGradient(colors: [.black, .black.opacity(0.2)], startPoint: .leading, endPoint: .trailing)) : AnyShapeStyle(.clear), in: SlantBar())
                .overlay(alignment: .bottom) { Rectangle().fill(on ? Color(hex: "#D9D9D4") : .clear).frame(height: 1) }
        case .rebirth:
            Text(label).font(.system(size: small ? 14 : 13, weight: .bold))
                .padding(.horizontal, 16).frame(minHeight: 44)
                .foregroundStyle(on ? .white : Color(hex: "#C9CBCD"))
                .background(Color.black.opacity(on ? 1 : 0.78), in: AngledTab())
                .overlay(AngledTab().stroke(on ? Look.rebirthGlow : .clear, lineWidth: 1.5))
                .shadow(color: on ? Look.rebirthGlow.opacity(0.8) : .clear, radius: 5)
        case .rdr2:
            Text(label).font(.system(size: small ? 15 : 15, weight: .heavy).width(.condensed)).tracking(0.6)
                .padding(.horizontal, 12).frame(minHeight: 44)
                .foregroundStyle(on ? .white : style.dim)
                .overlay(alignment: .bottom) { Rectangle().fill(on ? Look.rdrRed : .clear).frame(height: 3) }
        case .plain:
            Text(label)
                .font(small ? .callout.weight(.medium) : .system(size: 13, weight: .bold))
                .tracking(small ? 0 : 1.2)
                .padding(.horizontal, 14).frame(minHeight: 44)
                .foregroundStyle(on ? style.ground : style.ink)
                .background(on ? (small ? style.ink : style.accent) : style.panel, in: GuideShape())
        }
    }
}
