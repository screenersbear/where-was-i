import SwiftUI

/// The guide's in-depth pages: boss fights in story order, then builds by character, then gear.
/// A first run lists only the bosses he has reached, so no name gives the story away.
struct GuidesView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    @Environment(\.openRoute) private var openRoute
    let loaded: LoadedPack

    var body: some View {
        let pack = loaded.pack
        let progress = model.progress(pack.id)
        let engine = Engine(pack: pack)
        let all = pack.guides ?? []
        let shown = all.filter { engine.shows($0, progress) }
        let hiddenBosses = all.filter { $0.kind == "boss" && !engine.shows($0, progress) }.count
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Text("Bosses and builds").font(style.title(30)).foregroundStyle(style.ink)
                group("Boss fights", shown.filter { $0.kind == "boss" }, pack: pack)
                if hiddenBosses > 0 {
                    Text(hiddenBosses == 1 ? "1 more boss further on, kept hidden until you get there."
                         : "\(hiddenBosses) more bosses further on, kept hidden until you get there.")
                        .font(.footnote).foregroundStyle(style.dim)
                }
                group("Builds", shown.filter { $0.kind == "build" }, pack: pack)
                group("Gear and upgrades", shown.filter { $0.kind == "gear" }, pack: pack)
            }
            .padding(20)
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func group(_ title: String, _ pages: [GuidePage], pack: Pack) -> some View {
        if !pages.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                Eyebrow(text: "\(title) (\(pages.count))").padding(.bottom, 4)
                ForEach(pages) { g in
                    Button { Feedback.tap(); openRoute(.guide(g.id)) } label: {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(g.title).font(style.title(19)).foregroundStyle(style.ink).multilineTextAlignment(.leading)
                                let sub = subtitle(g, pack: pack)
                                if !sub.isEmpty { Text(sub).font(.footnote).foregroundStyle(style.dim) }
                            }
                            Spacer(minLength: 8)
                            Image(systemName: "chevron.right").font(.system(size: 13, weight: .light)).foregroundStyle(style.dim)
                        }
                        .padding(.vertical, 10).frame(minHeight: 52)
                        .overlay(alignment: .bottom) { Rectangle().fill(style.ink.opacity(0.14)).frame(height: 1) }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityIdentifier("guide-\(g.id)")
                }
            }
        }
    }

    private func subtitle(_ g: GuidePage, pack: Pack) -> String {
        [g.who, g.chapter.map { pack.chapterName($0) }, g.area.flatMap { pack.area($0)?.name }, g.level]
            .compactMap { $0 }.joined(separator: " · ")
    }
}

/// One boss fight, build or piece of gear: what it is weak to, then each section of short lines.
struct GuidePageView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    @Environment(\.openRoute) private var openRoute
    let loaded: LoadedPack
    let id: String

    var body: some View {
        let pack = loaded.pack
        ScrollView {
            if let g = pack.guide(id) {
                VStack(alignment: .leading, spacing: 16) {
                    Eyebrow(text: g.kind == "boss" ? "Boss fight" : (g.kind == "build" ? "Build" : "Gear and upgrades"))
                    Text(g.title).font(style.title(30)).foregroundStyle(style.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("guide-title")
                    let meta = [g.who, g.chapter.map { pack.chapterName($0) }, g.area.flatMap { pack.area($0)?.name }, g.level]
                        .compactMap { $0 }
                    if !meta.isEmpty {
                        Text(meta.joined(separator: " · ").uppercased()).font(.system(size: 11, weight: .semibold))
                            .tracking(1.1).foregroundStyle(style.dim)
                    }
                    if let weak = g.weak, !weak.isEmpty { chips("Weak to", weak, color: style.accent) }
                    if let resist = g.resist, !resist.isEmpty { chips("Resists", resist, color: style.accent2) }
                    ForEach(Array(g.sections.enumerated()), id: \.offset) { i, section in
                        Card {
                            Eyebrow(text: section.title)
                            ForEach(Array(section.lines.enumerated()), id: \.offset) { _, line in
                                HStack(alignment: .firstTextBaseline, spacing: 10) {
                                    Circle().fill(style.accent).frame(width: 5, height: 5).offset(y: -3)
                                    Text(line).foregroundStyle(style.ink).fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("guide-section-\(i + 1)")
                    }
                    if g.sources == 1 { OneGuide() }
                    ForEach(pack.sameFight(as: g)) { other in
                        PackButton(title: "Same fight: \(other.title)", icon: "arrow.right") { openRoute(.guide(other.id)) }
                            .accessibilityIdentifier("same-fight-\(other.id)")
                    }
                    if let step = g.step, pack.step(step) != nil {
                        PackButton(title: "Where is this fight?", icon: "map") { openRoute(.step(step)) }
                    } else if let quest = g.quest, pack.quest(quest) != nil {
                        PackButton(title: "Open its quest", icon: "map") { openRoute(.quest(quest)) }
                    }
                }
                .padding(20)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    private func chips(_ label: String, _ items: [String], color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label.uppercased()).font(.system(size: 11, weight: .bold)).tracking(1.2).foregroundStyle(style.dim)
            FlowChips(items: items, color: color)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Short labels that wrap onto more lines when they don't fit.
struct FlowChips: View {
    @Environment(\.packStyle) private var style
    let items: [String]
    let color: Color

    var body: some View {
        ChipLayout(spacing: 6) {
            ForEach(items, id: \.self) { item in
                Text(item).font(.system(size: 14, weight: .semibold)).foregroundStyle(style.ink)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .overlay(GuideShape(radius: 3).strokeBorder(color, lineWidth: 1.5))
            }
        }
    }
}

struct ChipLayout: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 320
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > 0 && x + s.width > width { x = 0; y += row + spacing; row = 0 }
            x += s.width + spacing
            row = max(row, s.height)
        }
        return CGSize(width: width, height: y + row)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, row: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > bounds.minX && x + s.width > bounds.maxX { x = bounds.minX; y += row + spacing; row = 0 }
            v.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
            x += s.width + spacing
            row = max(row, s.height)
        }
    }
}

/// A button to a quest's boss page, from a page without the navigation path.
struct BossGuideLink: View {
    @Environment(\.openRoute) private var openRoute
    let guide: GuidePage

    var body: some View {
        PackButton(title: "How to beat \(guide.title)", icon: "shield") { openRoute(.guide(guide.id)) }
            .accessibilityIdentifier("boss-guide")
    }
}
