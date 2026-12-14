import SwiftUI

/// One place in Rebirth's tab strip: one of the book's log tabs under the game's own short name, or the quest map.
struct RebirthSlot: Identifiable {
    /// The log tab's id, or mapID for the quest map.
    let id: String
    let label: String
    /// The log tab, for its tally. nil for the map.
    let tab: MenuTab?

    static let mapID = "map"

    /// The strip as the game has it, the same on the log and the map: Story, Quests, Map, Intel, and Games
    /// when the book has a games tab. Each of the book's tabs takes the place its kinds fit; one that fits
    /// none follows at the end under its own short name, so nothing in the log is left out.
    static func strip(pack: Pack, progress: GameProgress, engine: Engine) -> [RebirthSlot] {
        let tabs = pack.logLayout.tabs
        var used: Set<String> = []
        func take(_ place: String) -> LogTab? {
            guard let t = tabs.first(where: { slotKind($0) == place && !used.contains($0.id) }) else { return nil }
            used.insert(t.id)
            return t
        }
        func slot(_ t: LogTab, _ label: String) -> RebirthSlot {
            RebirthSlot(id: t.id, label: label,
                        tab: MenuTab(id: t.id, title: t.title, count: MenuShown.tally(engine.log(t, progress))))
        }
        var out: [RebirthSlot] = []
        if let t = take("story") { out.append(slot(t, "Story")) }
        if let t = take("quests") { out.append(slot(t, "Quests")) }
        if pack.hasMaps { out.append(RebirthSlot(id: mapID, label: "Map", tab: nil)) }
        if let t = take("intel") { out.append(slot(t, "Intel")) }
        if let t = take("games") { out.append(slot(t, "Games")) }
        for t in tabs where !used.contains(t.id) {
            out.append(slot(t, MenuTab.short(t.title, dropLead: true)))
        }
        return out
    }

    /// Which of the game's tabs a log tab belongs under, by the kinds it lists.
    private static func slotKind(_ t: LogTab) -> String {
        if t.show.contains("story") { return "story" }
        if t.show.contains(where: { ["intel", "collectible", "challenge"].contains($0) }) { return "intel" }
        if t.show.contains(where: { ["minigame", "cards"].contains($0) }) { return "games" }
        return "quests"
    }
}

/// Rebirth's one tab strip: black, pointed at both ends, the tab you're on white with a glow under it
/// (gold for Intel, as the game's Intel menu has it; green for the rest). It sits at the top of the log and
/// of the map, the same on both; Map opens the quest map.
struct RebirthTopTabs: View {
    let slots: [RebirthSlot]
    /// The lit tab: a log tab's id, or RebirthSlot.mapID on the map.
    let selection: String
    /// "log-tab" on the log; the map uses "map-tab" so the two strips never share an id.
    var idPrefix = "log-tab"
    let pick: (RebirthSlot) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(slots) { slot in tab(slot) }
        }
        .padding(.horizontal, 14)
        .background(PointedBar().fill(Color(hex: "#151515")))
    }

    private func tab(_ slot: RebirthSlot) -> some View {
        let on = slot.id == selection
        let glow = slot.label == "Intel" ? Color(hex: "#E2B44C") : Look.rebirthGlow
        return Button { Feedback.tap(); pick(slot) } label: {
            Text(slot.label).font(RB.font(15, on ? "Bold" : "Medium"))
                .foregroundStyle(on ? .white : Color(hex: "#C9CBCD"))
                .lineLimit(1).minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, minHeight: 46)
                .background {
                    if on {
                        Ellipse().fill(RadialGradient(colors: [glow.opacity(0.75), glow.opacity(0)], center: .center,
                                                      startRadius: 0, endRadius: 34))
                            .frame(width: 66, height: 24).offset(y: 16)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(label(slot))
        .accessibilityIdentifier("\(idPrefix)-\(slot.id)")
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func label(_ slot: RebirthSlot) -> String {
        guard let t = slot.tab else { return "Quest map" }
        return "\(slot.label): \(t.title), \(t.count.done) of \(t.count.total) done"
    }
}
