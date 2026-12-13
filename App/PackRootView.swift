import SwiftUI

enum Route: Hashable {
    case findSpot, step(String), quest(String), sideQuests, ask, stats, replayCheck, missed
}

/// Inside one game: its own colours and a stack of pages.
struct PackRootView: View {
    @EnvironmentObject var model: AppModel
    let loaded: LoadedPack
    @State private var path: [Route] = []

    var body: some View {
        let style = PackStyle(loaded.pack.theme)
        NavigationStack(path: $path) {
            PackHomeView(loaded: loaded, path: $path)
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
                        }
                    }
                    .packPage(loaded: loaded, page: route.pageName(loaded.pack))
                }
        }
        .tint(style.accent)
        .environment(\.packStyle, style)
        .environment(\.openRoute, OpenRouteAction { path.append($0) })
        .preferredColorScheme(.dark)
        .onAppear {
            // A tab on the shelf's front book opens its part straight away.
            if let start = model.startRoute { path = [start]; model.startRoute = nil }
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
            .background(style.ground.ignoresSafeArea())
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
