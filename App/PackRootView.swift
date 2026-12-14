import SwiftUI

enum Route: Hashable {
    case findSpot, step(String), quest(String), sideQuests, ask, stats, replayCheck, missed, howItWorks, guides, guide(String), hints
    /// The quest map, opened on one quest or step when given.
    case map(String?)
}

/// Inside one game: its own colours and a stack of pages.
struct PackRootView: View {
    @EnvironmentObject var model: AppModel
    let loaded: LoadedPack
    @State private var path: [Route] = []
    @State private var askDifficulty = false
    /// The quest menu's tab, here so Rebirth's tab strip on the map can switch it.
    @State private var logTab = ""

    /// The first time he opens a game with difficulties, it asks which one he plays on.
    /// Screen tests only see the question when they ask for it.
    private var shouldAsk: Bool {
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-uiTest") && !args.contains("-askDifficulty") { return false }
        return loaded.pack.difficulties != nil && model.progress(loaded.pack.id).difficulty == nil
    }

    var body: some View {
        let style = PackStyle(LookPreview.apply(loaded.pack.theme))
        NavigationStack(path: $path) {
            PackHomeView(loaded: loaded, path: $path, logTab: $logTab)
                .navigationDestination(for: Route.self) { route in
                    Group {
                        switch route {
                        case .findSpot: FindSpotView(loaded: loaded, path: $path)
                        case .step(let id): StepDetailView(loaded: loaded, id: id, path: $path)
                        case .quest(let id): QuestDetailView(loaded: loaded, id: id)
                        case .sideQuests: SideQuestsView(loaded: loaded)
                        case .ask: AskView(loaded: loaded, path: $path)
                        case .stats: StatsView(loaded: loaded)
                        case .replayCheck: ReplayCheckView(loaded: loaded, path: $path)
                        case .missed: MissedView(loaded: loaded)
                        case .howItWorks: HowItWorksView(loaded: loaded)
                        case .guides: GuidesView(loaded: loaded)
                        case .guide(let id): GuidePageView(loaded: loaded, id: id)
                        case .map(let id): QuestMapView(loaded: loaded, focus: id, path: $path, logTab: $logTab)
                        case .hints: HintsView(loaded: loaded)
                        }
                    }
                    .packPage(loaded: loaded, page: route.pageName(loaded.pack))
                }
        }
        .tint(style.accent)
        .environment(\.packStyle, style)
        .environment(\.openRoute, OpenRouteAction { path.append($0) })
        .environment(\.mapLinks, MapLinks(pack: loaded.pack))
        .preferredColorScheme(style.scheme)
        .onAppear {
            // A tab on the shelf's front book opens its part straight away.
            if let start = model.startRoute { path = [start]; model.startRoute = nil }
            // Rebirth used to keep the difficulty as one of his stats; carry it over.
            if let levels = loaded.pack.difficulties, model.progress(loaded.pack.id).difficulty == nil,
               let old = model.progress(loaded.pack.id).stats["difficulty"], levels.contains(old) {
                model.update(loaded.pack.id) { $0.difficulty = old }
            }
            if shouldAsk { askDifficulty = true }
        }
        .sheet(isPresented: $askDifficulty) {
            DifficultyAsk(loaded: loaded).environment(\.packStyle, style).environmentObject(model).presentationDetents([.medium])
                .preferredColorScheme(style.scheme)
        }
    }
}

extension Route {
    func pageName(_ pack: Pack) -> String {
        switch self {
        case .findSpot: return "Find my spot"
        case .step(let id), .quest(let id): return pack.title(of: id)
        case .sideQuests: return "Side quests"
        case .ask: return "Ask"
        case .stats: return "Stats"
        case .replayCheck: return "What I've done"
        case .missed: return "What I missed"
        case .howItWorks: return "How the game works"
        case .guides: return "Bosses and builds"
        case .guide(let id): return pack.guide(id)?.title ?? "Guide"
        case .map: return "Map"
        case .hints: return "Don't miss"
        }
    }
}

/// Every page inside a game gets the game's ground colour.
struct PackPage: ViewModifier {
    @Environment(\.packStyle) private var style
    let loaded: LoadedPack
    let page: String

    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .background(alignment: .topTrailing) {
                // The world's line drawing, faint behind the top of the page (the home page draws its own).
                if page != "Home" {
                    MotifShape(kind: style.motif ?? "rings").stroke(style.accent.opacity(0.1), lineWidth: 1)
                        .frame(width: 240, height: 240).offset(x: 90, y: -60)
                        .allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            .background { ZStack { style.ground; LookBackdrop() }.ignoresSafeArea().accessibilityHidden(true) }
            .toolbarBackground(style.ground, for: .navigationBar)
            .toolbarBackgroundVisibility(.visible, for: .navigationBar)
            .toolbar {
                if page != "Home" {
                    ToolbarItem(placement: .principal) {
                        Text(page.uppercased()).font(.system(size: 12, weight: .bold)).tracking(1.6)
                            .foregroundStyle(style.accent).lineLimit(1)
                    }
                }
            }
    }
}

extension View {
    func packPage(loaded: LoadedPack, page: String) -> some View { modifier(PackPage(loaded: loaded, page: page)) }
}
