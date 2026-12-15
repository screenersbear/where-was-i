import SwiftUI

/// What the quest menu shows right now: the tab, the region, the groups and the entry the cursor is on.
/// Worked out once per draw, so the list, the region band and the hint bar agree.
struct MenuShown {
    let tab: LogTab?
    /// Whether this tab goes region by region, and the regions he can page through.
    let regional: Bool
    let areas: [Area]
    let region: String
    let groups: [LogGroup]
    /// The entry the cursor is on: the one he picked, else the one he's doing.
    let picked: LogEntry?
    /// The story step or quest the guide would send him to next.
    let next: String?
    /// Done and total in what's listed.
    let count: (done: Int, total: Int)

    var paged: Bool { regional && !areas.isEmpty }

    init(pack: Pack, progress: GameProgress, engine: Engine, tab: String, region: String, selected: String?) {
        let layout = pack.logLayout
        let current = layout.tabs.first(where: { $0.id == tab }) ?? layout.tabs.first
        self.tab = current
        next = engine.nextUp(progress).first?.id
        guard let current else {
            regional = false; areas = []; self.region = ""; groups = []; picked = nil; count = (0, 0)
            return
        }
        let byRegion = layout.regions == true && !current.show.contains("story")
        regional = byRegion
        // The region shown: the one he picked, or where he is now, so the menu follows him after Find my spot.
        let chapterArea = engine.currentChapter(progress).flatMap { pack.chapter($0)?.area }
        let here = engine.nextUp(progress).first?.area ?? chapterArea ?? pack.areas.first?.id ?? ""
        let reached = engine.reachedAreas(progress)
        let found = pack.areas.filter { a in
            (reached?.contains(a.id) ?? true) && pack.quests.contains { $0.area == a.id && current.show.contains($0.kind) }
        }
        let want = region.isEmpty ? here : region
        let pick = found.contains(where: { $0.id == want }) ? want : found.first?.id ?? ""
        areas = found
        self.region = pick
        let listed = engine.log(current, progress, region: byRegion ? pick : nil)
        groups = listed
        count = Self.tally(listed)
        let entries = listed.flatMap(\.entries)
        // Like the game, the cursor starts on what he's doing: the first started entry, then the first open one.
        picked = entries.first(where: { $0.id == selected })
            ?? entries.first(where: { $0.state == .started }) ?? entries.first(where: { $0.state == .open }) ?? entries.first
    }

    static func tally(_ groups: [LogGroup]) -> (done: Int, total: Int) {
        let all = groups.flatMap(\.entries)
        return (all.filter { $0.state == .done }.count, all.count + groups.reduce(0) { $0 + $1.hidden })
    }
}

extension MenuTab {
    /// A tab's name as short as the game's own tab bar has it: "Canvas of Prayers" is "Canvas",
    /// "Games and cards" is "Games". With dropLead, "Main story" is "Story" and "World intel" is "Intel".
    static func short(_ title: String, dropLead: Bool = false) -> String {
        var t = title
        for cut in [" of ", " and "] {
            if let r = t.range(of: cut) { t = String(t[..<r.lowerBound]) }
        }
        if dropLead {
            for lead in ["Main ", "World "] where t.hasPrefix(lead) && t.count > lead.count {
                let rest = t.dropFirst(lead.count)
                t = rest.prefix(1).uppercased() + rest.dropFirst()
            }
        }
        return t
    }
}

/// The small pictures on log entries: a story step's picture (art/steps/<id>.jpg) or a quest's
/// (art/quests/<id>.jpg) when the pack has one. Read from disk once, then kept.
@MainActor
enum MenuPictures {
    private static var cache: [String: UIImage] = [:]
    private static var missing: Set<String> = []

    static func picture(_ loaded: LoadedPack, id: String) -> UIImage? {
        let key = loaded.folder.path + "#" + id
        if let hit = cache[key] { return hit }
        if missing.contains(key) { return nil }
        let image = loaded.pack.step(id).flatMap { loaded.picture(for: $0) } ?? loaded.image("art/quests/\(id).jpg")
        if let image { cache[key] = image } else { missing.insert(key) }
        return image
    }
}

/// A line that runs under a label, steps down at 45 degrees and runs on under the value, like the rails
/// under Client and Reward in Lightning Returns' QUEST INFORMATION.
struct StepRail: Shape {
    var x: CGFloat
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: r.minX, y: r.minY))
            p.addLine(to: CGPoint(x: min(x, r.maxX), y: r.minY))
            p.addLine(to: CGPoint(x: min(x + r.height, r.maxX), y: r.maxY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        }
    }
}

/// A bar pointed at both ends, like Rebirth's tab bar and its command buttons.
struct PointedBar: Shape {
    var left = true
    var right = true
    func path(in r: CGRect) -> Path {
        Path { p in
            let cut = min(16, r.height * 0.45)
            p.move(to: CGPoint(x: r.minX + (left ? cut : 0), y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX - (right ? cut : 0), y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.midY))
            p.addLine(to: CGPoint(x: r.maxX - (right ? cut : 0), y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX + (left ? cut : 0), y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX, y: r.midY))
            p.closeSubpath()
        }
    }
}

/// The chapter chip or title at the top. A tap opens the chapter he's in, its story parts with his own picked;
/// the small button beside it opens the chapter switch, to change chapter or part. Without either, plain.
struct ChapterTap<Label: View>: View {
    /// Opens his chapter's story.
    let open: (() -> Void)?
    /// Opens the chapter switch.
    let change: (() -> Void)?
    /// The arrow and the swap mark's colour: white on Red Dead's dark header, the look's ink on Rebirth's light one.
    var ink: Color = .white.opacity(0.85)
    @ViewBuilder var label: Label

    var body: some View {
        HStack(spacing: 4) {
            if let open {
                Button { Feedback.tap(); open() } label: {
                    HStack(spacing: 6) {
                        label
                        Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold))
                            .foregroundStyle(ink).accessibilityHidden(true)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityHint("Opens this chapter's story")
                .accessibilityIdentifier("open-chapter")
            } else {
                label
            }
            if let change {
                Button { Feedback.tap(); change() } label: {
                    Image(systemName: "arrow.left.arrow.right").font(.system(size: 14, weight: .bold))
                        .foregroundStyle(ink)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Change chapter")
                .accessibilityHint("Change the chapter or part you're on")
                .accessibilityIdentifier("open-chapter-switch")
            }
        }
    }
}

/// One button hint along the bottom, about the entry the cursor is on: Ask, Show on map, Back.
struct MenuHint: Identifiable {
    let id: String
    let label: String
    /// What a screen reader says.
    let full: String
    /// The game pad mark beside it: "triangle", "circle", "square" or "xmark".
    let glyph: String
    /// Lightning Returns puts this one at the left, apart from the rest.
    var lead = false
    let action: () -> Void
}

/// The game's button hints along the bottom: Lightning Returns' marks and words on black, Rebirth's
/// black pointed buttons on a frosted bar, Red Dead's condensed capitals with the mark after the word.
/// Every ground is solid, so the list never shows through the bar or sits under a button.
struct MenuHints: View {
    @Environment(\.packStyle) private var style
    let hints: [MenuHint]

    var body: some View {
        HStack(spacing: style.lookKind == .rebirth ? 8 : 4) {
            if let lead = hints.first(where: \.lead) { button(lead) }
            Spacer(minLength: 0)
            ForEach(hints.filter { !$0.lead }) { button($0) }
        }
        .padding(.horizontal, style.lookKind == .rebirth ? 10 : 12)
        .padding(.vertical, style.lookKind == .rebirth ? 8 : 6)
        .background { ground.ignoresSafeArea(edges: .bottom) }
    }

    private func button(_ h: MenuHint) -> some View {
        Button { Feedback.tap(); h.action() } label: {
            HStack(spacing: 7) {
                if style.lookKind != .rdr2 { mark(h.glyph) }
                Text(style.lookKind == .rdr2 ? h.label.uppercased() : h.label)
                    .font(font).tracking(style.lookKind == .rdr2 ? 1 : 0)
                    .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.8)
                if style.lookKind == .rdr2 { mark(h.glyph) }
            }
            .padding(.horizontal, style.lookKind == .rebirth ? 22 : 8)
            .frame(minHeight: 44)
            .background {
                if style.lookKind == .rebirth { PointedBar().fill(Color(hex: "#151515")) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(h.full)
        .accessibilityIdentifier(h.id)
    }

    private func mark(_ glyph: String) -> some View {
        Image(systemName: "\(glyph).circle").font(.system(size: 17, weight: .light))
            .foregroundStyle(.white).accessibilityHidden(true)
    }

    private var font: Font {
        switch style.lookKind {
        case .lr: return .custom("AvenirNext-Regular", size: 16)
        case .rdr2: return .custom("AvenirNextCondensed-Bold", size: 16)
        default: return RB.font(16, "Medium")
        }
    }

    @ViewBuilder
    private var ground: some View {
        switch style.lookKind {
        case .lr:
            Color.black
                .overlay(alignment: .top) { Rectangle().fill(LR.silver.opacity(0.5)).frame(height: 1) }
        case .rebirth:
            // A solid frosted bar, as on the board: nothing in the list shows through it or sits under its buttons.
            RB.frost
                .overlay(alignment: .top) { Rectangle().fill(Color(hex: "#C6CAD1")).frame(height: 1) }
        default:
            Color(hex: "#151414")
                .overlay(alignment: .top) { Rectangle().fill(RD.rule).frame(height: 1).padding(.horizontal, 12) }
        }
    }
}
