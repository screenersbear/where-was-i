import SwiftUI

// Each part of the game menu, drawn the way its game draws it. The games' own versions live in
// LRMenu.swift, RebirthMenu.swift and RDRMenu.swift (rows and panels in LRInfoPanel, RebirthLog, RDRLog);
// what is shown is worked out in MenuShown.swift, the page strip and region arrows are in MenuStrip.swift.

struct MenuHeader: View {
    @Environment(\.packStyle) private var style
    let loaded: LoadedPack
    let progress: GameProgress
    /// Opens his chapter's story, from the chapter's name.
    var onOpen: (() -> Void)? = nil
    /// Opens the chapter switch, from the small button beside it.
    var onChapter: (() -> Void)? = nil

    var body: some View {
        switch style.lookKind {
        case .lr: LRHeader(loaded: loaded, progress: progress)
        case .rebirth: RebirthHeader(loaded: loaded, progress: progress, onOpen: onOpen, onChapter: onChapter)
        default: RDRHeader(loaded: loaded, progress: progress, onOpen: onOpen, onChapter: onChapter)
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
        // Rebirth's tabs are one strip pinned at the top of the page (RebirthTopTabs in RebirthStrip.swift).
        case .rebirth: EmptyView()
        default: RDRTabs(tabs: tabs, selection: selection, pick: pick)
        }
    }
}

/// Red Dead's summary tile over the list: a paper map, how many are done and where camp is.
struct MenuSummary: View {
    @Environment(\.packStyle) private var style
    let loaded: LoadedPack
    let progress: GameProgress
    let count: (done: Int, total: Int)

    var body: some View {
        if style.lookKind == .rdr2, count.total > 0 { RDRSummary(loaded: loaded, progress: progress, count: count) }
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
    /// The tab's short name, like "Side quests".
    let kind: String
    let done: Int
    let total: Int
    /// Folded or open, for a header that folds its chapter or region away. nil: it doesn't fold.
    var folded: Bool? = nil

    var body: some View {
        switch style.lookKind {
        case .lr: LRGroupHeader(title: title, kind: kind, done: done, total: total, folded: folded)
        case .rebirth: RebirthGroupHeader(title: title, done: done, total: total, folded: folded)
        default: RDRGroupHeader(title: title, done: done, total: total, folded: folded)
        }
    }
}

/// The thin chevron on a header that folds: pointing right while folded, down while open.
struct FoldMark: View {
    let folded: Bool?
    let ink: Color

    var body: some View {
        if let folded {
            Image(systemName: folded ? "chevron.right" : "chevron.down")
                .font(.system(size: 12, weight: .medium)).foregroundStyle(ink)
                .frame(width: 16).accessibilityHidden(true)
        }
    }
}

struct MenuRow: View {
    @Environment(\.packStyle) private var style
    let entry: LogEntry
    let selected: Bool
    var isNext = false
    var isNew = false
    let loaded: LoadedPack
    /// A small tag at the row's trailing end (chapter timing). nil shows nothing.
    var timing: AnyView? = nil

    var body: some View {
        let pack = loaded.pack
        let quest = pack.quest(entry.id)
        switch style.lookKind {
        case .lr:
            LRRow(entry: entry, selected: selected, isNew: isNew, stars: quest?.stars, hours: hours(pack, quest),
                  days: quest?.days, timing: timing)
        case .rebirth:
            RebirthCard(entry: entry, selected: selected, number: number(pack),
                        chapter: pack.step(entry.id)?.chapter ?? quest?.fromChapter,
                        from: entry.timing?.text?.hasPrefix("Opens in") == true ? quest?.fromChapter : nil,
                        picture: MenuPictures.picture(loaded, id: entry.id), timing: timing)
        default:
            RDRRow(entry: entry, selected: selected, isNext: isNext, timing: timing)
        }
    }

    /// When the giver is about: the quest's hours, "Any time" when it has none; a story step's own window.
    private func hours(_ pack: Pack, _ quest: Quest?) -> String {
        if let quest { return quest.hours?.text ?? "Any time" }
        return pack.step(entry.id)?.hours?.text ?? "———"
    }

    /// The same number the map's pins and the information panel use.
    private func number(_ pack: Pack) -> Int { pack.logNumber(entry.id) }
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
/// a dot for each region. Rebirth draws its own blue region band.
struct RegionPager: View {
    @Environment(\.packStyle) private var style
    let areas: [Area]
    let picked: String
    /// The tab's short name, like "Quests", for the tally.
    let kind: String
    let count: (done: Int, total: Int)
    let pick: (String) -> Void

    var body: some View {
        if style.lookKind == .rebirth {
            RebirthRegionBand(areas: areas, picked: picked, kind: kind, count: count, pick: pick)
        } else {
            plain
        }
    }

    private var plain: some View {
        let i = areas.firstIndex { $0.id == picked } ?? 0
        let name = areas.indices.contains(i) ? areas[i].name : ""
        return HStack(spacing: 0) {
            RegionArrow(areas: areas, to: i - 1, back: true, ink: nameInk, pick: pick)
            VStack(alignment: .leading, spacing: 4) {
                Text(style.capsTitles ? name.uppercased() : name)
                    .font(nameFont).foregroundStyle(nameInk).lineLimit(1).minimumScaleFactor(0.7)
                    .accessibilityIdentifier("log-region-\(picked)")
                    .accessibilityAddTraits(.isSelected)
                RegionDots(areas: areas, picked: picked, ink: nameInk)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // Red Dead's summary tile under the band already says how many are done, so the band doesn't.
            if style.lookKind != .rdr2 {
                Text("\(count.done) of \(count.total) done")
                    .font(.custom("AvenirNext-DemiBold", size: 12)).foregroundStyle(.white)
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(Capsule().fill(Color(hex: "#272727")))
            }
            RegionArrow(areas: areas, to: i + 1, back: false, ink: nameInk, pick: pick)
        }
        .padding(.vertical, 4)
        .background(band)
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
        case .rdr2:
            Rectangle().fill(Color(hex: "#1E1D1C"))
                .overlay(alignment: .bottom) { Rectangle().fill(Color(hex: "#C0C0C0").opacity(0.7)).frame(height: 1) }
        default:
            Rectangle().fill(.black.opacity(0.55))
        }
    }
}
