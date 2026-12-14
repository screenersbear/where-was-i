import SwiftUI

// Each part of the game menu, drawn the way its game draws it. The games' own versions live in
// LRMenu.swift, RebirthMenu.swift and RDRMenu.swift.

struct MenuHeader: View {
    @Environment(\.packStyle) private var style
    let loaded: LoadedPack
    let progress: GameProgress

    var body: some View {
        switch style.lookKind {
        case .lr: LRHeader(loaded: loaded, progress: progress)
        case .rebirth: RebirthHeader(loaded: loaded, progress: progress)
        default: RDRHeader(loaded: loaded, progress: progress)
        }
    }
}

struct MenuTabs: View {
    @Environment(\.packStyle) private var style
    let tabs: [MenuTab]
    let selection: String
    let pick: (String) -> Void

    var body: some View {
        switch style.lookKind {
        case .lr: LRTabs(tabs: tabs, selection: selection, pick: pick)
        case .rebirth: RebirthTabs(tabs: tabs, selection: selection, pick: pick)
        default: RDRTiles(tabs: tabs, selection: selection, pick: pick)
        }
    }
}

/// The column heads over the list. Only Lightning Returns' quest menu has them.
struct MenuColumns: View {
    @Environment(\.packStyle) private var style
    let story: Bool

    var body: some View {
        if style.lookKind == .lr { LRColumns(story: story) }
    }
}

struct MenuGroupHeader: View {
    @Environment(\.packStyle) private var style
    let title: String
    let done: Int
    let total: Int

    var body: some View {
        switch style.lookKind {
        case .lr: LRGroupHeader(title: title, done: done, total: total)
        case .rebirth: RebirthGroupHeader(title: title, done: done, total: total)
        default: RDRGroupHeader(title: title, done: done, total: total)
        }
    }
}

struct MenuRow: View {
    @Environment(\.packStyle) private var style
    let entry: LogEntry
    let selected: Bool
    let progress: GameProgress
    let pack: Pack

    var body: some View {
        switch style.lookKind {
        case .lr: LRRow(entry: entry, selected: selected, stars: pack.quest(entry.id)?.stars,
                        days: pack.quest(entry.id)?.days)
        case .rebirth: RebirthCard(entry: entry, selected: selected, number: number,
                                   from: entry.timing?.text?.hasPrefix("Opens in") == true ? pack.quest(entry.id)?.fromChapter : nil)
        default: RDRRow(entry: entry, selected: selected)
        }
    }

    private var number: Int {
        if let i = pack.steps.sorted(by: { $0.order < $1.order }).firstIndex(where: { $0.id == entry.id }) { return i + 1 }
        let same = pack.quests.filter { $0.area == entry.area && $0.kind == entry.kind }
        return (same.firstIndex { $0.id == entry.id } ?? 0) + 1
    }
}

/// "Previously": what he last did, where the game would show it.
struct MenuRecap: View {
    @Environment(\.packStyle) private var style
    let text: String

    var body: some View {
        switch style.lookKind {
        case .lr: LRHelpBar(text: text)
        case .rebirth: RebirthHint(text: text)
        default: RDRJournal(text: text)
        }
    }
}

/// The first visit, before he's told the guide anything.
struct MenuStart: View {
    @Environment(\.packStyle) private var style
    let start: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Answer a few quick questions and I'll show where you are and where to go next.")
                .font(style.lookKind == .rdr2 ? .custom("AvenirNextCondensed-Medium", size: 19) : .custom("AvenirNext-Medium", size: 17))
                .foregroundStyle(style.ink).fixedSize(horizontal: false, vertical: true)
            MenuActionButton(title: "Find my spot", icon: "location.viewfinder", primary: true) { start() }
                .accessibilityIdentifier("find-my-spot-start")
        }
        .padding(14)
        .background(style.lookKind == .rebirth ? AnyShapeStyle(Color(hex: "#BEC2C6")) : AnyShapeStyle(Color.black.opacity(0.45)))
    }
}

/// Picking a region, for logs that go region by region: arrows either side of the region's name and
/// a dot for each region, like Rebirth's region band.
struct RegionPager: View {
    @Environment(\.packStyle) private var style
    let areas: [Area]
    let picked: String
    let count: (done: Int, total: Int)
    let pick: (String) -> Void

    var body: some View {
        let i = areas.firstIndex { $0.id == picked } ?? 0
        let name = areas.indices.contains(i) ? areas[i].name : ""
        HStack(spacing: 0) {
            arrow("chevron.left", label: "Region before", id: "log-region-prev", to: i - 1)
            VStack(alignment: .leading, spacing: 4) {
                Text(style.capsTitles ? name.uppercased() : name)
                    .font(nameFont).foregroundStyle(nameInk).lineLimit(1).minimumScaleFactor(0.7)
                    .accessibilityIdentifier("log-region-\(picked)")
                    .accessibilityAddTraits(.isSelected)
                HStack(spacing: 6) {
                    ForEach(areas) { a in
                        Circle().fill(a.id == picked ? nameInk : nameInk.opacity(0.35))
                            .frame(width: a.id == picked ? 8 : 6, height: a.id == picked ? 8 : 6)
                    }
                }
                .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text("\(count.done)/\(count.total) Cleared")
                .font(.custom("AvenirNext-DemiBold", size: 12)).foregroundStyle(.white)
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background(Capsule().fill(Color(hex: "#272727")))
            arrow("chevron.right", label: "Next region", id: "log-region-next", to: i + 1)
        }
        .padding(.vertical, 4)
        .background(band)
    }

    private func arrow(_ icon: String, label: String, id: String, to: Int) -> some View {
        let ok = areas.indices.contains(to)
        return Button { if ok { Feedback.tap(); pick(areas[to].id) } } label: {
            Image(systemName: icon).font(.system(size: 15, weight: .bold)).foregroundStyle(nameInk)
                .frame(width: 44, height: 44).opacity(ok ? 1 : 0.3)
        }
        .buttonStyle(PressStyle())
        .disabled(!ok)
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }

    private var nameFont: Font {
        switch style.lookKind {
        case .rdr2: return .custom("Futura-CondensedExtraBold", size: 20)
        case .lr: return .system(size: 17, weight: .heavy).width(.expanded).italic()
        default: return .custom("AvenirNext-Bold", size: 19)
        }
    }

    private var nameInk: Color { style.lookKind == .plain ? style.ink : .white }

    @ViewBuilder
    private var band: some View {
        switch style.lookKind {
        case .rebirth:
            LinearGradient(colors: [Color(hex: "#3E7A3A"), Color(hex: "#0E350F"), Color(hex: "#0E350F").opacity(0.6)],
                           startPoint: .leading, endPoint: .trailing)
        case .rdr2:
            Rectangle().fill(Color(hex: "#1E1D1C"))
                .overlay(alignment: .bottom) { Rectangle().fill(Color(hex: "#C0C0C0").opacity(0.7)).frame(height: 1) }
        default:
            Rectangle().fill(.black.opacity(0.55))
        }
    }
}

/// The game's button hints along the bottom, here the guide's other pages.
struct MenuBar: View {
    @Environment(\.packStyle) private var style
    let items: [MenuBarItem]
    let go: (Route) -> Void

    var body: some View {
        HStack(spacing: style.lookKind == .rdr2 ? 6 : 2) {
            if style.lookKind == .rdr2 { Spacer(minLength: 0) }
            ForEach(items) { item in
                Button { go(item.route) } label: {
                    VStack(spacing: 3) {
                        Image(systemName: item.icon).font(.system(size: 12, weight: .bold))
                            .foregroundStyle(glyphInk)
                            .frame(width: 22, height: 22)
                            .background(Circle().fill(glyph))
                        Text(style.capsTitles ? item.label.uppercased() : item.label)
                            .font(labelFont).foregroundStyle(labelInk).lineLimit(1)
                    }
                    .frame(minWidth: 56, maxWidth: style.lookKind == .rdr2 ? nil : .infinity, minHeight: 52)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(item.full)
                .accessibilityIdentifier(item.id)
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 4)
        .background { barGround.ignoresSafeArea(edges: .bottom) }
    }

    private var labelFont: Font {
        switch style.lookKind {
        case .lr: return .system(size: items.count > 5 ? 9 : 10, weight: .heavy).width(items.count > 5 ? .standard : .expanded).italic()
        case .rdr2: return .custom("AvenirNextCondensed-DemiBold", size: 13)
        default: return .custom("AvenirNext-DemiBold", size: 11)
        }
    }

    private var labelInk: Color { style.lookKind == .lr ? Color(hex: "#E4E1E0") : .white }
    private var glyph: Color { style.lookKind == .rebirth ? .white : Color(hex: "#E4E1E0") }
    private var glyphInk: Color { style.lookKind == .rebirth ? Color(hex: "#5C5E69") : .black }

    @ViewBuilder
    private var barGround: some View {
        switch style.lookKind {
        case .lr:
            Color.black
                .overlay(alignment: .top) { Rectangle().fill(Color(hex: "#D9D9D4").opacity(0.6)).frame(height: 1) }
        case .rebirth:
            Color(hex: "#5C5E69")
        default:
            Color(hex: "#101012")
                .overlay(alignment: .top) { Rectangle().fill(Color(hex: "#C0C0C0").opacity(0.4)).frame(height: 1) }
        }
    }
}
