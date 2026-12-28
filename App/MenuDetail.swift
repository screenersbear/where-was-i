import SwiftUI

/// What the game's information panel shows for one entry, gathered once from the pack:
/// who gives it, where, the reward, when it runs, and the objectives in order.
struct MenuInfo {
    struct Fact: Identifiable {
        let label: String
        let value: String
        var id: String { label }
    }

    struct Objective: Identifiable {
        let id: Int
        let text: String
        let place: String?
        let hours: Hours?
        let missable: String?
        let oneSource: Bool
    }

    let entry: LogEntry
    let number: Int
    let kindLabel: String
    let facts: [Fact]
    let objectives: [Objective]
    let warning: String?
    let note: String?
    let giver: String?
    let hours: Hours?
    let hoursOneSource: Bool
    let stars: Int?
    let limit: String?
    let time: String?
    /// Where it is, in a few words: the spot, else the area.
    let placeName: String?
    let reward: String?
    /// The chapter it belongs to, for the chapter tag.
    let chapter: Int?
    /// The checklist boxes he has ticked, in the playthrough he's in.
    let ticks: Set<Int>
    /// Ticks one checklist box, or clears it. nil leaves the boxes as they are.
    var tick: ((Int) -> Void)? = nil

    init(_ e: LogEntry, pack: Pack, progress: GameProgress, engine: Engine) {
        entry = e
        time = progress.time
        ticks = progress.ticked(e.id)
        let area = pack.area(e.area)?.name ?? e.area
        var facts: [Fact] = []
        reward = pack.quest(e.id)?.reward
        if let step = pack.step(e.id) {
            number = pack.logNumber(step.id)   // its part in the chapter, as its card shows
            kindLabel = step.chapter.map { pack.chapterName($0) } ?? "Main quest"
            facts.append(Fact(label: "Where", value: [area, step.place].compactMap { $0 }.joined(separator: " · ")))
            placeName = step.place ?? area
            chapter = step.chapter
            if let boss = step.boss { facts.append(Fact(label: "Fight", value: boss)) }
            objectives = step.directions.enumerated().map {
                Objective(id: $0.offset, text: $0.element, place: nil, hours: nil, missable: nil, oneSource: false)
            }
            warning = e.state == .done ? nil : step.warning
            giver = nil
            hours = e.state == .done ? nil : step.hours
            hoursOneSource = false
            stars = nil
            limit = step.fromDay.map { "From Day \($0)" }
            note = nil
        } else if let q = pack.quest(e.id) {
            number = pack.logNumber(q.id)
            kindLabel = q.category ?? (q.kind == "canvas" ? "Canvas of Prayers" : "Side quest")
            if let giver = q.giver { facts.append(Fact(label: "Client", value: giver)) }
            facts.append(Fact(label: "Where", value: [area, q.place].compactMap { $0 }.joined(separator: " · ")))
            placeName = q.place ?? area
            chapter = q.fromChapter
            if e.state != .later, e.state != .done, let opens = q.requiresText.flatMap(Self.opens) {
                facts.append(Fact(label: "Opens", value: opens))
            }
            if let reward = q.reward { facts.append(Fact(label: "Reward", value: reward)) }
            if let fight = q.fight, let enemy = fight.enemy {
                facts.append(Fact(label: "Fight", value: [enemy, fight.note].compactMap { $0 }.joined(separator: ". ")))
            }
            if pack.chapters != nil { facts.append(Fact(label: pack.story == nil ? "Chapter" : "When", value: engine.replayHint(q))) }
            if let hard = q.hard { facts.append(Fact(label: "On Hard", value: hard)) }
            if let steps = q.questSteps, !steps.isEmpty {
                objectives = steps.enumerated().map {
                    Objective(id: $0.offset, text: $0.element.text, place: $0.element.place, hours: $0.element.hours,
                              missable: $0.element.missable, oneSource: $0.element.hoursSources == 1)
                }
            } else {
                objectives = q.directions.enumerated().map {
                    Objective(id: $0.offset, text: $0.element, place: nil, hours: nil, missable: nil, oneSource: false)
                }
            }
            warning = nil
            giver = q.giver
            hours = e.state == .done ? nil : q.hours
            hoursOneSource = q.hoursSources == 1
            stars = q.stars
            limit = q.days.flatMap(Self.days)
            // What it needs shows as Opens while it's open; the note keeps what can lose it, or why it's locked.
            note = e.state == .later ? e.needs : e.missable.map { "Missable: \($0)" }
        } else {
            number = 0; kindLabel = ""; objectives = []; warning = nil; giver = nil; hours = nil
            hoursOneSource = false; stars = nil; limit = nil; note = nil; placeName = nil; chapter = nil
        }
        self.facts = facts
    }

    /// The facts a panel shows apart from who gives it, where and the reward, which some panels set out on their own.
    var otherFacts: [Fact] { facts.filter { !["Client", "Where", "Reward"].contains($0.label) } }

    /// "Opens after X." as the Opens line's "After X".
    static func opens(_ text: String) -> String? {
        var t = text.trimmingCharacters(in: .whitespaces)
        if t.lowercased().hasPrefix("opens ") { t = String(t.dropFirst(6)) }
        if t.hasSuffix(".") { t = String(t.dropLast()) }
        guard !t.isEmpty else { return nil }
        return t.prefix(1).uppercased() + t.dropFirst()
    }

    /// How far down the objectives he is: all ticked when done, else the boxes he ticked; the first box
    /// he hasn't ticked is the current one.
    func ticked(_ i: Int) -> Bool { entry.state == .done || ticks.contains(i) }
    func current(_ i: Int) -> Bool {
        canTick && i == objectives.first(where: { !ticks.contains($0.id) })?.id
    }
    /// Its boxes can be ticked one by one until it's done; a locked one's can't.
    var canTick: Bool { entry.state != .done && entry.state != .later }

    static func days(_ d: DayRange) -> String? {
        switch (d.from, d.to) {
        case let (a?, b?): return "Day \(a) to \(b)"
        case let (a?, nil): return "From Day \(a)"
        case let (nil, b?): return "Until Day \(b)"
        default: return nil
        }
    }
}

/// The picked entry's information panel, in the game's own panel.
struct MenuDetail: View {
    @Environment(\.packStyle) private var style
    @Environment(\.mapLinks) private var mapLinks
    @Environment(\.openRoute) private var openRoute
    let info: MenuInfo
    let isNext: Bool
    let boss: GuidePage?
    let guide: (String) -> Void
    let open: () -> Void
    let done: () -> Void
    /// Show it on the quest map, as the hint bar along the bottom does. Rebirth then leaves the panel's own button out.
    var showOnMap: (() -> Void)? = nil
    /// A small tag under the title (chapter timing). nil shows nothing.
    var timing: AnyView? = nil

    var body: some View {
        Group {
            switch style.lookKind {
            case .lr: LRInfoPanel(info: info, timing: timing) { actions }
            case .rebirth: RebirthInfoPanel(info: info, timing: timing) { actions }
            default: RDRInfoPanel(info: info, timing: timing) { actions }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("menu-detail")
    }

    /// What he can do from the panel: finish the story step he's on, mark a quest done, open its full page,
    /// see it on the map. Ask is in the hint bar along the bottom.
    private var actions: some View {
        let e = info.entry
        return VStack(spacing: 8) {
            if e.isStory && isNext && e.state != .done {
                MenuActionButton(title: "Done, what's next", icon: "checkmark", primary: true, action: done)
                    .accessibilityIdentifier("done-next")
            } else if !e.isStory && (e.state == .open || e.state == .started) {
                MenuActionButton(title: "Mark done", icon: "checkmark", primary: true, action: done)
                    .accessibilityIdentifier("menu-done")
            }
            if let boss {
                MenuActionButton(title: "How to beat \(boss.title)", icon: "shield") { guide(boss.id) }
                    .accessibilityIdentifier("menu-boss")
            }
            // Rebirth's hint bar along the bottom already has Show on map for the picked entry; once is enough.
            if mapLinks.pinned.contains(e.id) && !(style.lookKind == .rebirth && showOnMap != nil) {
                MenuActionButton(title: "Show on map", icon: "map") { openRoute(.map(e.id)) }
                    .accessibilityIdentifier("show-on-map")
            }
            HStack(spacing: 8) {
                MenuActionButton(title: e.isStory ? "Where is that?" : "Full page", icon: "doc.text", action: open)
                    .accessibilityIdentifier("menu-open")
            }
        }
    }
}

/// One line of a panel's checklist: a tap ticks its box, or clears it, while the entry isn't done.
struct ObjectiveTap: ViewModifier {
    let info: MenuInfo
    let id: Int

    func body(content: Content) -> some View {
        Group {
            if let tick = info.tick, info.canTick {
                Button { Feedback.tap(); tick(id) } label: { content.contentShape(Rectangle()) }
                    .buttonStyle(PressStyle())
                    .accessibilityHint(info.ticked(id) ? "Clears this box" : "Ticks this box")
            } else {
                content
            }
        }
        .accessibilityValue(info.ticked(id) ? "Done" : "")
        .accessibilityIdentifier("menu-objective-\(id + 1)")
    }
}

extension View {
    func objectiveTap(_ info: MenuInfo, _ id: Int) -> some View { modifier(ObjectiveTap(info: info, id: id)) }
}

/// A button inside the information panel, shaped like the game's own command buttons.
struct MenuActionButton: View {
    @Environment(\.packStyle) private var style
    let title: String
    let icon: String
    var primary = false
    let action: () -> Void

    var body: some View {
        Button { Feedback.tap(); action() } label: {
            HStack(spacing: 8) {
                Image(systemName: icon).font(.system(size: 13, weight: .semibold))
                Text(style.capsTitles ? title.uppercased() : title).font(font).tracking(style.capsTitles ? 1 : 0)
                    .lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundStyle(ink)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(background)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
    }

    private var font: Font {
        switch style.lookKind {
        case .lr: return .system(size: 13, weight: .heavy).width(.expanded).italic()
        case .rdr2: return .custom("AvenirNextCondensed-DemiBold", size: 16)
        default: return .custom("AvenirNext-DemiBold", size: 15)
        }
    }

    private var ink: Color {
        switch style.lookKind {
        case .rebirth: return .white
        default: return primary ? .white : style.ink
        }
    }

    @ViewBuilder
    private var background: some View {
        switch style.lookKind {
        case .lr:
            SlantBar().fill(LinearGradient(colors: [.black.opacity(primary ? 0.9 : 0.7), .black.opacity(0.35)],
                                           startPoint: .leading, endPoint: .trailing))
                .overlay(SlantBar().stroke(Color(hex: primary ? "#ACE4E1" : "#888592"), lineWidth: 1))
        case .rebirth:
            Capsule().fill(primary ? Color(hex: "#0B3693") : Color(hex: "#272727"))
                .overlay(Capsule().strokeBorder(primary ? Color(hex: "#6B9CC5") : .clear, lineWidth: 1.5))
        default:
            Rectangle().fill(Color(hex: "#363536"))
                .overlay(Rectangle().strokeBorder(primary ? Look.rdrRed : Color(hex: "#C0C0C0").opacity(0.4),
                                                  lineWidth: primary ? 2 : 1))
        }
    }
}

/// A quest giver's hours or a step's time window, in the panel.
struct MenuHours: View {
    let info: MenuInfo

    var body: some View {
        if let hours = info.hours {
            if info.entry.isStory { HoursLine(hours: hours, time: info.time) }
            else { GiverHours(giver: info.giver, hours: hours, time: info.time, oneSource: info.hoursOneSource) }
        }
    }
}
