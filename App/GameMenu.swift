import SwiftUI

/// Home for a pack dressed as its game: the game's own quest menu, not the guide-book page.
/// A header like the game's (Lightning Returns' doomsday clock, Rebirth's tab bar, Red Dead's chapter title),
/// the log's tabs, a list of entries with the game's selection marker, and the picked entry's information
/// panel opening under it. The guide's other pages sit in a bar at the bottom, like the game's button hints.
struct GameMenuHome: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    let loaded: LoadedPack
    @Binding var path: [Route]
    @State private var tab = ""
    @State private var region = ""
    @State private var selected: String?
    @State private var asking: LogEntry?

    private var pack: Pack { loaded.pack }

    var body: some View {
        let progress = model.progress(pack.id)
        let engine = Engine(pack: pack)
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                MenuHeader(loaded: loaded, progress: progress)
                if pack.has("replay") { ModeSwitch(loaded: loaded) }
                if progress.isReplay {
                    ReplayHome(loaded: loaded, path: $path)
                } else if progress.isEmpty {
                    MenuStart { path.append(.findSpot) }
                } else {
                    if let last = engine.previouslyOn(progress).first { MenuRecap(text: last.recap ?? last.title) }
                    let next = engine.nextUp(progress)
                    let choices = engine.otherStarts(progress)
                    if let step = next.first, !choices.isEmpty {
                        AreaChoiceCard(loaded: loaded, starts: [step] + choices, progress: progress, path: $path)
                    }
                }
                questMenu(progress, engine)
                if !progress.isReplay, !progress.isEmpty, pack.stats.contains(where: { $0.kind == "number" }) {
                    StatsCheck(loaded: loaded)
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            MenuBar(items: barItems(progress)) { route in Feedback.tap(); path.append(route) }
        }
        .onChange(of: progress.updatedAt) { region = "" }
        .sheet(item: $asking) { entry in askSheet(entry) }
    }

    // MARK: The quest menu

    @ViewBuilder
    private func questMenu(_ progress: GameProgress, _ engine: Engine) -> some View {
        let layout = pack.logLayout
        if let current = layout.tabs.first(where: { $0.id == tab }) ?? layout.tabs.first {
            let tabs = layout.tabs.map { t in
                MenuTab(id: t.id, title: t.title, count: count(engine.log(t, progress)))
            }
            MenuTabs(tabs: tabs, selection: current.id) { pick in
                withAnimation(Motion.calm) { tab = pick; selected = nil }
            }
            let regional = layout.regions == true && !current.show.contains("story")
            let picked = regionPick(current, progress, engine)
            let paged = regional && !picked.areas.isEmpty
            if paged {
                RegionPager(areas: picked.areas, picked: picked.id,
                            count: count(engine.log(current, progress, region: picked.id))) { id in
                    withAnimation(Motion.calm) { region = id; selected = nil }
                }
            }
            let groups = engine.log(current, progress, region: regional ? picked.id : nil)
            let entries = groups.flatMap(\.entries)
            let pick = entries.first { $0.id == selected }?.id ?? defaultPick(entries)
            MenuColumns(story: current.show.contains("story"))
            if groups.isEmpty {
                Text("Nothing here yet.").foregroundStyle(style.dim).padding(.vertical, 12)
            }
            ForEach(groups) { group in
                VStack(alignment: .leading, spacing: 4) {
                    if !paged || groups.count > 1 {
                        MenuGroupHeader(title: group.title, done: group.entries.filter { $0.state == .done }.count,
                                        total: group.entries.count + group.hidden)
                    }
                    ForEach(group.entries) { e in
                        Button {
                            Feedback.tap()
                            withAnimation(Motion.calm) { selected = e.id }
                        } label: {
                            MenuRow(entry: e, selected: e.id == pick, progress: progress, pack: pack)
                        }
                        .buttonStyle(PressStyle())
                        .accessibilityIdentifier("log-\(e.id)")
                        .accessibilityAddTraits(e.id == pick ? .isSelected : [])
                        if e.id == pick {
                            MenuDetail(info: MenuInfo(e, pack: pack, progress: progress, engine: engine),
                                       isNext: engine.nextUp(progress).first?.id == e.id,
                                       boss: bossPage(e, progress, engine),
                                       guide: { id in path.append(.guide(id)) },
                                       open: { path.append(e.isStory ? .step(e.id) : .quest(e.id)) },
                                       ask: { asking = e },
                                       done: { model.markDone(e.id, pack: pack) })
                            .id(e.id)
                            .transaction { $0.animation = nil }
                        }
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

    /// The boss page for this entry's fight, once a first run may show it.
    private func bossPage(_ e: LogEntry, _ progress: GameProgress, _ engine: Engine) -> GuidePage? {
        guard let g = e.isStory ? pack.bossGuide(forStep: e.id) : pack.bossGuide(forQuest: e.id),
              engine.shows(g, progress) else { return nil }
        return g
    }

    private func count(_ groups: [LogGroup]) -> (done: Int, total: Int) {
        let all = groups.flatMap(\.entries)
        return (all.filter { $0.state == .done }.count, all.count + groups.reduce(0) { $0 + $1.hidden })
    }

    /// The region shown: the one he picked, or where he is now, so the menu follows him after Find my spot.
    private func regionPick(_ current: LogTab, _ progress: GameProgress, _ engine: Engine) -> (id: String, areas: [Area]) {
        let chapterArea = engine.currentChapter(progress).flatMap { pack.chapter($0)?.area }
        let here = engine.nextUp(progress).first?.area ?? chapterArea ?? pack.areas.first?.id ?? ""
        let reached = engine.reachedAreas(progress)
        let areas = pack.areas.filter { a in
            (reached?.contains(a.id) ?? true) && pack.quests.contains { $0.area == a.id && current.show.contains($0.kind) }
        }
        let want = region.isEmpty ? here : region
        return (areas.contains { $0.id == want } ? want : areas.first?.id ?? "", areas)
    }

    /// Like the game, the cursor starts on what he's doing: the first started entry, then the first open one.
    private func defaultPick(_ entries: [LogEntry]) -> String? {
        (entries.first { $0.state == .started } ?? entries.first { $0.state == .open } ?? entries.first)?.id
    }

    // MARK: The bar of other pages

    private func barItems(_ progress: GameProgress) -> [MenuBarItem] {
        var items: [MenuBarItem] = []
        if progress.isReplay {
            items.append(MenuBarItem(label: "Done", full: "What I've done", icon: "checklist", id: "replay-check", route: .replayCheck))
            items.append(MenuBarItem(label: "Missed", full: "Everything I missed", icon: "tray", id: "Everything I missed", route: .missed))
        } else {
            items.append(MenuBarItem(label: "My spot", full: "Find my spot", icon: "location.viewfinder", id: "find-my-spot", route: .findSpot))
        }
        items.append(MenuBarItem(label: "Progress", full: "All progress", icon: "list.bullet", id: "Side quests and progress", route: .sideQuests))
        items.append(MenuBarItem(label: "Ask", full: "Ask a question", icon: "magnifyingglass", id: "Ask a question", route: .ask))
        if pack.hasMaps {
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

struct MenuTab: Identifiable {
    let id: String
    let title: String
    let count: (done: Int, total: Int)
}

struct MenuBarItem: Identifiable {
    let label: String
    let full: String
    let icon: String
    let id: String
    let route: Route
}
