import SwiftUI

// Final Fantasy VII Rebirth's own menus (refs/STYLE.md): frosted light grey with a green wash at the left,
// a black pointed tab bar whose active tab glows green, a blue chapter chip and region band, picture cards
// with a number circle and a gold chapter tag, blue selection with a diamond cursor outside the card, green
// Complete and red "From Chapter" pills, and a detail panel under a black pointed header with step pills.
// The cards and the panel are in RebirthLog.swift.

enum RB {
    static let ink = Color(hex: "#191411")
    static let dim = Color(hex: "#45484D")
    static let blue = Color(hex: "#0B3693")
    static let glow = Color(hex: "#6B9CC5")
    static let pill = Color(hex: "#272727")
    static let frost = Color(hex: "#E2E3E3")
    static let panel = Color(hex: "#BEC2C6")
    /// The chapter chip and the region band's blue.
    static let chip = Color(hex: "#1D64C8")
    /// The picked card's strip.
    static let pick = Color(hex: "#1F5FCC")
    static let gold = Color(hex: "#D9AE3C")
    static func font(_ size: CGFloat, _ weight: String = "DemiBold") -> Font { .custom("AvenirNext-\(weight)", size: size) }

    /// A stand-in for the game's small picture on each card, coloured by kind of entry.
    static func thumb(_ kind: String) -> (colors: [Color], icon: String) {
        switch kind {
        case "story": return ([Color(hex: "#1F3B63"), Color(hex: "#3E6E9E")], "book.fill")
        case "intel", "collectible", "challenge":
            return ([Color(hex: "#2E5266"), Color(hex: "#6096BB")], kind == "intel" ? "antenna.radiowaves.left.and.right" : "sparkles")
        case "minigame", "cards": return ([Color(hex: "#4A2E5C"), Color(hex: "#8A5FA8")], "gamecontroller.fill")
        default: return ([Color(hex: "#1D5532"), Color(hex: "#43844C")], "person.2.fill")
        }
    }
}

struct RebirthHeader: View {
    let loaded: LoadedPack
    let progress: GameProgress
    var onChapter: (() -> Void)? = nil

    var body: some View {
        let pack = loaded.pack
        let chapter = Engine(pack: pack).currentChapter(progress)
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(pack.platform.uppercased()).font(RB.font(10, "Bold")).tracking(1.2).foregroundStyle(RB.dim)
                Text(pack.title).font(RB.font(22, "Bold")).foregroundStyle(RB.ink).lineLimit(2).minimumScaleFactor(0.7)
                    .accessibilityIdentifier("pack-title")
            }
            Spacer(minLength: 6)
            if let chapter, !progress.isEmpty {
                VStack(alignment: .trailing, spacing: 3) {
                    ChapterTap(action: onChapter) {
                        Text(pack.chapterName(chapter)).font(RB.font(16, "DemiBold")).foregroundStyle(.white)
                            .padding(.leading, 18).padding(.trailing, 14).frame(minHeight: 36)
                            .background(AngledTab().fill(RB.chip))
                            .frame(minHeight: 44)
                    }
                    if let title = pack.chapter(chapter)?.title {
                        Text(title).font(RB.font(12, "Medium")).foregroundStyle(RB.dim).lineLimit(1)
                    }
                }
            }
        }
    }
}

/// The black tab bar pointed at both ends; the tab you're on is white with a green glow under it.
/// Rebirth's names are short ("Story", "Intel"), and the quest map sits third, as the game's Map tab does.
struct RebirthTabs: View {
    let tabs: [MenuTab]
    let selection: String
    var onMap: (() -> Void)? = nil
    let pick: (String) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(tabs.enumerated()), id: \.element.id) { i, t in
                tab(t)
                if i == min(1, tabs.count - 1), let onMap { mapTab(onMap) }
            }
        }
        .padding(.horizontal, 14)
        .background(PointedBar().fill(Color(hex: "#151515")))
    }

    private func tab(_ t: MenuTab) -> some View {
        let on = t.id == selection
        // Intel glows gold, as the game's Intel menu does; the rest glow green.
        let glow = t.id == "world" || t.id == "intel" ? Color(hex: "#E2B44C") : Look.rebirthGlow
        return Button { Feedback.tap(); pick(t.id) } label: {
            Text(MenuTab.short(t.title, dropLead: true)).font(RB.font(15, on ? "Bold" : "Medium"))
                .foregroundStyle(on ? .white : Color(hex: "#C9CBCD"))
                .lineLimit(1).minimumScaleFactor(0.75)
                .frame(maxWidth: .infinity, minHeight: 46)
                .background {
                    if on {
                        Ellipse().fill(RadialGradient(colors: [glow.opacity(0.75), glow.opacity(0)], center: .center,
                                                      startRadius: 0, endRadius: 34))
                            .frame(width: 70, height: 26).offset(y: 16)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("\(t.title), \(t.count.done) of \(t.count.total) done")
        .accessibilityIdentifier("log-tab-\(t.id)")
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func mapTab(_ open: @escaping () -> Void) -> some View {
        Button { Feedback.tap(); open() } label: {
            Text("Map").font(RB.font(15, "Medium")).foregroundStyle(Color(hex: "#C9CBCD"))
                .frame(maxWidth: .infinity, minHeight: 46).contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("Quest map")
        .accessibilityIdentifier("log-tab-map")
    }
}

/// The region band: a round map mark, the region's name on a blue band, then the region dots with arrows
/// and how many of its quests are done.
struct RebirthRegionBand: View {
    let areas: [Area]
    let picked: String
    let kind: String
    let count: (done: Int, total: Int)
    let pick: (String) -> Void

    var body: some View {
        let i = areas.firstIndex { $0.id == picked } ?? 0
        let name = areas.indices.contains(i) ? areas[i].name : ""
        HStack(alignment: .top, spacing: 6) {
            ZStack {
                Circle().fill(Color(hex: "#151515"))
                Circle().strokeBorder(.white, lineWidth: 2.5).padding(4)
                Image(systemName: "map").font(.system(size: 18, weight: .semibold)).foregroundStyle(.white)
            }
            .frame(width: 54, height: 54)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(name).font(RB.font(20, "DemiBold")).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(LinearGradient(stops: [.init(color: Color(hex: "#1C5BBF"), location: 0),
                                                       .init(color: Color(hex: "#2A6AD0"), location: 0.6),
                                                       .init(color: Color(hex: "#2A6AD0").opacity(0), location: 1)],
                                               startPoint: .leading, endPoint: .trailing))
                    .padding(.top, 8)
                    .accessibilityIdentifier("log-region-\(picked)")
                    .accessibilityAddTraits(.isSelected)
                HStack(spacing: 0) {
                    RegionArrow(areas: areas, to: i - 1, back: true, ink: RB.ink, size: 11, pick: pick)
                    RegionDots(areas: areas, picked: picked, ink: RB.ink, on: RB.chip)
                    RegionArrow(areas: areas, to: i + 1, back: false, ink: RB.ink, size: 11, pick: pick)
                    Text("\(kind) \(count.done) of \(count.total) done").font(RB.font(14, "Medium")).foregroundStyle(RB.ink)
                        .lineLimit(1).minimumScaleFactor(0.8)
                    Spacer(minLength: 0)
                }
            }
        }
    }
}

struct RebirthGroupHeader: View {
    let title: String
    let done: Int
    let total: Int

    var body: some View {
        HStack {
            Text(title).font(RB.font(15, "Bold")).foregroundStyle(RB.ink)
            Spacer()
            Text("\(done) of \(total) done").font(RB.font(13, "Medium")).foregroundStyle(RB.ink)
        }
        .padding(.top, 10)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// What he did last, on a frosted strip with a blue edge.
struct RebirthHint: View {
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Rectangle().fill(RB.blue).frame(width: 3)
            VStack(alignment: .leading, spacing: 3) {
                Text("PREVIOUSLY").font(RB.font(10, "Bold")).tracking(1.2).foregroundStyle(RB.dim)
                Text(text).font(RB.font(14, "Medium")).foregroundStyle(RB.ink).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 4).fill(RB.frost.opacity(0.9)))
        .accessibilityElement(children: .combine)
    }
}

