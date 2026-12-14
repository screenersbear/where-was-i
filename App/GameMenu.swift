import SwiftUI

/// Home for a pack dressed as its game: the game's own quest menu, not the guide-book page.
/// A header like the game's (Lightning Returns' doomsday clock, Rebirth's chapter chip, Red Dead's chapter
/// title), the log's tabs, a list of entries with the game's selection marker, and the picked entry's
/// information panel opening under it. The guide's other pages sit in a strip under the header; the game's
/// button hints along the bottom act on the entry the cursor is on.
struct GameMenuHome: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    let loaded: LoadedPack
    @Binding var path: [Route]
    /// The tab he's on, kept by the book (PackRootView) so Rebirth's tab strip on the map can switch it.
    @Binding var tab: String
    @State private var region = ""
    @State private var selected: String?
    @State private var asking: LogEntry?
    @State private var switching = false
    /// Whether the strip of extras under the header is open. nil until he taps it: open on a first visit,
    /// closed once he has progress.
    @State private var extrasOpen: Bool?

    private var pack: Pack { loaded.pack }

    // MARK: Slots for parts that plug in

    /// The chapter switch, opened from Rebirth's chapter chip and Red Dead's chapter title. nil leaves them plain.
    private var chapterSwitch: (() -> Void)? {
        pack.chapters == nil ? nil : { switching = true }
    }
    /// The quest map as Rebirth's Map tab. nil leaves the tab out. (Lightning Returns and Red Dead list it in pageItems.)
    private var openMap: (() -> Void)? {
        pack.hasMaps ? { path.append(.map(nil)) } : nil
    }
    /// Show one entry on the quest map, from the hint bar and the panel. nil leaves the button out.
    private func showOnMap(_ e: LogEntry) -> (() -> Void)? {
        Engine(pack: pack).showsOnMap(e.id, model.progress(pack.id)) ? { path.append(.map(e.id)) } : nil
    }
    /// A small tag after an entry's title, in its row (short, on one line) and its panel (the whole sentence).
    /// nil shows nothing.
    private func timingTag(_ e: LogEntry, row: Bool = false) -> AnyView? {
        guard e.timing != nil else { return nil }
        return AnyView(TimingTag(timing: e.timing, besidePill: row && style.lookKind == .rebirth, compact: row))
    }

    var body: some View {
        let progress = model.progress(pack.id)
        let engine = Engine(pack: pack)
        let shown = MenuShown(pack: pack, progress: progress, engine: engine, tab: tab, region: region, selected: selected)
        let strip = style.lookKind == .rebirth ? RebirthSlot.strip(pack: pack, progress: progress, engine: engine) : []
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                MenuHeader(loaded: loaded, progress: progress, onChapter: chapterSwitch)
                extras(shown, progress, engine)
                if progress.isReplay {
                    ReplayHome(loaded: loaded, path: $path)
                } else if progress.isEmpty {
                    MenuStart { path.append(.findSpot) }
                } else {
                    let next = engine.nextUp(progress)
                    let choices = engine.otherStarts(progress)
                    if let step = next.first, !choices.isEmpty {
                        AreaChoiceCard(loaded: loaded, starts: [step] + choices, progress: progress, path: $path)
                    }
                }
                questMenu(shown, progress, engine)
                if !progress.isReplay, !progress.isEmpty, pack.stats.contains(where: { $0.kind == "number" }) {
                    StatsCheck(loaded: loaded)
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            // Rebirth's one tab strip, pinned at the top: Story, Quests, Map, Intel (and Games), the same on every screen.
            if !strip.isEmpty {
                RebirthTopTabs(slots: strip, selection: shown.tab?.id ?? "") { slot in
                    if slot.id == RebirthSlot.mapID {
                        openMap?()
                    } else {
                        withAnimation(Motion.calm) { tab = slot.id; selected = nil }
                    }
                }
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background(style.ground)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { MenuHints(hints: hints(shown)) }
        .onChange(of: progress.updatedAt) { region = "" }
        .onChange(of: progress.isEmpty) { extrasOpen = nil }   // back to its default: closed once he has progress
        .sheet(item: $asking) { entry in askSheet(entry) }
        .sheet(isPresented: $switching) {
            ChapterSwitch(loaded: loaded)
                .environment(\.packStyle, style)
                .environmentObject(model)
                .presentationDetents([.large])
                .preferredColorScheme(style.scheme)
        }
    }

    // MARK: The folded strip under the header

    /// The guide's other pages, the playthrough switch, "Previously" and the don't-miss hints, folded into one
    /// line under the header so the quest list starts high, as in the game. Open until he has progress.
    private func extras(_ shown: MenuShown, _ progress: GameProgress, _ engine: Engine) -> some View {
        let area = shown.region.isEmpty ? nil : shown.region
        let last = progress.isEmpty ? nil : engine.previouslyOn(progress).first
        let recap = last.map { $0.recap ?? $0.title }
        let hints = progress.isEmpty ? 0 : engine.hints(progress, area: area).count
        let open = Binding<Bool>(get: { extrasOpen ?? progress.isEmpty }, set: { extrasOpen = $0 })
        return MenuExtras(recap: progress.isReplay ? nil : recap, hints: hints, open: open) {
            MenuBar(items: pageItems(progress)) { route in Feedback.tap(); path.append(route) }
            if pack.has("replay") { ModeSwitch(loaded: loaded) }
            if !progress.isReplay, let recap { MenuRecap(text: recap) }
            if !progress.isEmpty {
                DontMissCard(loaded: loaded, area: area, folded: true) { path.append(.hints) }
            }
        }
    }

    // MARK: The quest menu

    @ViewBuilder
    private func questMenu(_ shown: MenuShown, _ progress: GameProgress, _ engine: Engine) -> some View {
        if let current = shown.tab {
            let tabs = pack.logLayout.tabs.map { t in
                MenuTab(id: t.id, title: t.title, count: MenuShown.tally(engine.log(t, progress)))
            }
            let kind = MenuTab.short(current.title, dropLead: style.lookKind == .rebirth)
            // Rebirth's tabs are the strip pinned at the top of the page.
            if style.lookKind != .rebirth {
                MenuTabs(tabs: tabs, selection: current.id, pick: { pick in
                    withAnimation(Motion.calm) { tab = pick; selected = nil }
                })
            }
            if shown.paged {
                RegionPager(areas: shown.areas, picked: shown.region, kind: kind, count: shown.count, pick: { id in
                    withAnimation(Motion.calm) { region = id; selected = nil }
                })
            }
            MenuSummary(loaded: loaded, progress: progress, count: shown.count)
            // Lightning Returns puts the region's name over its column heads, as on the board.
            let lrColumns = style.lookKind == .lr
            if !lrColumns || shown.groups.isEmpty { MenuColumns(story: current.show.contains("story")) }
            let firstGroup = shown.groups.first?.id
            if shown.groups.isEmpty {
                Text("Nothing here yet.").foregroundStyle(style.dim).padding(.vertical, 12)
            }
            ForEach(shown.groups) { group in
                VStack(alignment: .leading, spacing: style.lookKind == .lr ? 0 : 6) {
                    if !shown.paged || shown.groups.count > 1 {
                        MenuGroupHeader(title: group.title, kind: kind, done: group.entries.filter { $0.state == .done }.count,
                                        total: group.entries.count + group.hidden)
                    }
                    if lrColumns && group.id == firstGroup { MenuColumns(story: current.show.contains("story")) }
                    if progress.isReplay, let parts = TimingBucket.split(group.entries) {
                        // A replay splits the list by when each quest can be done.
                        ForEach(parts) { part in
                            TimingHeading(part: part)
                            ForEach(part.entries) { e in entryRow(e, shown, progress, engine) }
                        }
                    } else {
                        ForEach(group.entries) { e in entryRow(e, shown, progress, engine) }
                    }
                    if group.hidden > 0 {
                        Text(group.hidden == 1 ? "1 more step further on, kept hidden."
                             : "\(group.hidden) more steps further on, kept hidden.")
                            .font(.footnote).foregroundStyle(style.dim).padding(.vertical, 6)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func entryRow(_ e: LogEntry, _ shown: MenuShown, _ progress: GameProgress, _ engine: Engine) -> some View {
        let on = e.id == shown.picked?.id
        Button {
            Feedback.tap()
            model.markOpened(e.id, packID: pack.id)
            withAnimation(Motion.calm) { selected = e.id }
        } label: {
            MenuRow(entry: e, selected: on, isNext: shown.next == e.id, isNew: isNew(e, progress),
                    loaded: loaded, timing: timingTag(e, row: true))
        }
        .buttonStyle(PressStyle())
        .accessibilityIdentifier("log-\(e.id)")
        .accessibilityAddTraits(on ? .isSelected : [])
        if on {
            MenuDetail(info: MenuInfo(e, pack: pack, progress: progress, engine: engine),
                       isNext: shown.next == e.id,
                       boss: bossPage(e, progress, engine),
                       guide: { id in path.append(.guide(id)) },
                       open: { path.append(e.isStory ? .step(e.id) : .quest(e.id)) },
                       done: { model.markDone(e.id, pack: pack) },
                       showOnMap: showOnMap(e),
                       timing: timingTag(e))
            .id(e.id)
            .transaction { $0.animation = nil }
        }
    }

    /// The game's NEW tag: a quest open to him that he hasn't opened in the log yet (not while replaying).
    private func isNew(_ e: LogEntry, _ progress: GameProgress) -> Bool {
        !e.isStory && e.state == .open && !progress.isReplay && !(progress.opened ?? []).contains(e.id)
    }

    /// The boss page for this entry's fight, once a first run may show it.
    private func bossPage(_ e: LogEntry, _ progress: GameProgress, _ engine: Engine) -> GuidePage? {
        guard let g = e.isStory ? pack.bossGuide(forStep: e.id) : pack.bossGuide(forQuest: e.id),
              engine.shows(g, progress) else { return nil }
        return g
    }

    // MARK: The hints along the bottom, about the entry the cursor is on

    private func hints(_ shown: MenuShown) -> [MenuHint] {
        var list: [MenuHint] = []
        if style.lookKind == .lr, let tab = shown.tab {
            // Lightning Returns keeps the tab's tally at the left; it opens all progress.
            let name = MenuTab.short(tab.title)
            list.append(MenuHint(id: "Side quests and progress", label: "\(name) \(shown.count.done) / \(shown.count.total)",
                                 full: "\(name), \(shown.count.done) of \(shown.count.total) done. All progress",
                                 glyph: "circle", lead: true, action: { path.append(.sideQuests) }))
        }
        if let e = shown.picked, e.state != .later {
            list.append(MenuHint(id: "menu-ask", label: "Ask", full: "Ask about \(e.title)", glyph: "triangle",
                                 action: { asking = e }))
        } else {
            list.append(MenuHint(id: "menu-ask", label: "Ask", full: "Ask a question", glyph: "triangle",
                                 action: { path.append(.ask) }))
        }
        if let e = shown.picked, let map = showOnMap(e) {
            list.append(MenuHint(id: "menu-map", label: "Show on map", full: "Show \(e.title) on the map",
                                 glyph: style.lookKind == .rdr2 ? "square" : "circle", action: map))
        }
        if style.lookKind == .rdr2 {
            list.append(MenuHint(id: "menu-back", label: "Back", full: "Back to the shelf", glyph: "circle",
                                 action: { model.backToShelf() }))
        }
        return list
    }

    // MARK: The strip of the guide's other pages

    private func pageItems(_ progress: GameProgress) -> [MenuBarItem] {
        var items: [MenuBarItem] = []
        if progress.isReplay {
            items.append(MenuBarItem(label: "Done", full: "What I've done", icon: "checklist", id: "replay-check", route: .replayCheck))
            items.append(MenuBarItem(label: "Missed", full: "Everything I missed", icon: "tray", id: "Everything I missed", route: .missed))
        } else {
            items.append(MenuBarItem(label: "My spot", full: "Find my spot", icon: "location.viewfinder", id: "find-my-spot", route: .findSpot))
        }
        // Lightning Returns has its tally in the hint bar, which opens the same page.
        if style.lookKind != .lr {
            items.append(MenuBarItem(label: "Progress", full: "All progress", icon: "list.bullet", id: "Side quests and progress", route: .sideQuests))
        }
        items.append(MenuBarItem(label: "Ask", full: "Ask a question", icon: "magnifyingglass", id: "Ask a question", route: .ask))
        if pack.hasMaps && style.lookKind != .rebirth {
            items.append(MenuBarItem(label: "Map", full: "Quest map", icon: "map", id: "open-map", route: .map(nil)))
        }
        if !(pack.guides ?? []).isEmpty {
            items.append(MenuBarItem(label: "Bosses", full: "Bosses and builds", icon: "shield", id: "bosses-and-builds", route: .guides))
        }
        if pack.facts.contains(where: { $0.title != nil }) || pack.difficulties != nil {
            items.append(MenuBarItem(label: "How", full: "How the game works", icon: "book", id: "how-it-works", route: .howItWorks))
        }
        items.append(MenuBarItem(label: "Stats", full: "My stats", icon: "chart.bar", id: "My stats", route: .stats))
        return items
    }

    private func askSheet(_ entry: LogEntry) -> some View {
        NavigationStack {
            ScrollView { PageAsk(loaded: loaded, id: entry.id).padding(20) }
                .background(style.ground.ignoresSafeArea())
                .navigationTitle(entry.title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { Feedback.tap(); asking = nil }.frame(minHeight: 44)
                    }
                }
        }
        .environment(\.packStyle, style)
        .environmentObject(model)
        .presentationDetents([.medium, .large])
        .preferredColorScheme(style.scheme)
    }
}
