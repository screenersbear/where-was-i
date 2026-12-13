import SwiftUI

enum Route: Hashable {
    case findSpot, step(String), quest(String), sideQuests, ask, stats, replayCheck, missed
}

/// Inside one game: its own colours, a stack of pages, and the flag button on every page.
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

/// Every page inside a game gets the game's ground colour and a flag button in the top corner.
struct PackPage: ViewModifier {
    @Environment(\.packStyle) private var style
    let loaded: LoadedPack
    let page: String
    @State private var flagging = false

    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .background(style.ground.ignoresSafeArea())
            .toolbarBackground(style.ground, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { Feedback.tap(); flagging = true } label: {
                        Image(systemName: "flag").font(.body.weight(.light)).frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Flag something on this page")
                    .accessibilityIdentifier("flag-button")
                }
            }
            .sheet(isPresented: $flagging) {
                FlagSheet(packID: loaded.id, page: page).environment(\.packStyle, style)
            }
    }
}

extension View {
    func packPage(loaded: LoadedPack, page: String) -> some View { modifier(PackPage(loaded: loaded, page: page)) }
}

/// The game's home: a one-line recap, what's next, and side quests nearby.
struct PackHomeView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    let loaded: LoadedPack
    @Binding var path: [Route]
    @State private var showAllRecap = false

    var body: some View {
        let pack = loaded.pack
        let engine = Engine(pack: pack)
        let progress = model.progress(pack.id)
        let next = engine.nextUp(progress)
        let recap = engine.previouslyOn(progress)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(pack.title).font(style.title(34)).foregroundStyle(style.ink)
                    .accessibilityIdentifier("pack-title")
                if pack.has("replay") { ModeSwitch(loaded: loaded) }
                if progress.isReplay {
                    ReplayHome(loaded: loaded, path: $path)
                } else if progress.isEmpty {
                    firstVisit
                } else {
                    if pack.has("clock") { ClockCard(pack: pack, progress: progress) }
                    if let first = recap.first { recapCard(first, more: Array(recap.dropFirst())) }
                    if let step = next.first { nextCard(step, engine: engine, progress: progress) }
                    if pack.stats.contains(where: { $0.kind == "number" }) { StatsCheck(loaded: loaded) }
                    nearby(engine: engine, progress: progress, area: next.first?.area)
                }
                VStack(spacing: 10) {
                    if progress.isReplay {
                        PackButton(title: "What I've done", icon: "checklist") { path.append(.replayCheck) }
                            .accessibilityIdentifier("replay-check")
                        PackButton(title: "Everything I missed", icon: "sparkle.magnifyingglass") { path.append(.missed) }
                    } else {
                        PackButton(title: "Find my spot", icon: "location.viewfinder", filled: progress.isEmpty) {
                            path.append(.findSpot)
                        }
                        .accessibilityIdentifier("find-my-spot")
                    }
                    PackButton(title: "Side quests and progress", icon: "list.bullet") { path.append(.sideQuests) }
                    PackButton(title: "Ask a question", icon: "text.bubble") { path.append(.ask) }
                    PackButton(title: "My stats", icon: "slider.horizontal.3") { path.append(.stats) }
                }
                .padding(.top, 4)
            }
            .padding(20)
        }
        .packPage(loaded: loaded, page: "Home")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button { Feedback.tap(); model.backToShelf() } label: {
                    Label("Shelf", systemImage: "books.vertical").labelStyle(.titleAndIcon)
                        .frame(minHeight: 44)
                }
                .accessibilityIdentifier("back-to-shelf")
            }
        }
    }

    private var firstVisit: some View {
        Card {
            Eyebrow(text: "Welcome back")
            Text("Answer a few quick questions and I'll show where you are and where to go next.")
                .foregroundStyle(style.ink)
        }
    }

    private func recapCard(_ first: Step, more: [Step]) -> some View {
        Card {
            Eyebrow(text: "Previously")
            Text(first.recap ?? first.title).foregroundStyle(style.ink)
            if showAllRecap {
                ForEach(more) { s in Text(s.recap ?? s.title).foregroundStyle(style.dim).font(.callout) }
            }
            if !more.isEmpty {
                Button(showAllRecap ? "Less" : "More") { Feedback.tap(); withAnimation(Motion.calm) { showAllRecap.toggle() } }
                    .font(.footnote.weight(.semibold)).frame(minHeight: 44)
            }
        }
    }

    private func nextCard(_ step: Step, engine: Engine, progress: GameProgress) -> some View {
        Card {
            Eyebrow(text: progress.active.contains(step.id) ? "You're on" : "Next up")
            Text(step.title).font(style.title(24)).foregroundStyle(style.ink)
            Text(placeLine(step)).font(.callout).foregroundStyle(style.dim)
            if let hours = step.hours {
                HoursLine(hours: hours, time: progress.time)
            }
            if let first = step.directions.first { Text(first).foregroundStyle(style.ink) }
            HStack(spacing: 10) {
                PackButton(title: "Where is that?", icon: "map") { path.append(.step(step.id)) }
                PackButton(title: "Done, what's next", icon: "checkmark", filled: true) {
                    model.markDone(step.id, pack: loaded.pack)
                }
                .accessibilityIdentifier("done-next")
            }
        }
        .accessibilityIdentifier("next-up")
    }

    private func placeLine(_ step: Step) -> String {
        let area = loaded.pack.area(step.area)?.name ?? step.area
        return [area, step.place].compactMap { $0 }.joined(separator: " · ")
    }

    @ViewBuilder
    private func nearby(engine: Engine, progress: GameProgress, area: String?) -> some View {
        if let area {
            let list = engine.sideQuests(progress, area: area)
            if !list.ready.isEmpty {
                Card {
                    Eyebrow(text: "Nearby in \(loaded.pack.area(area)?.name ?? area)")
                    ForEach(list.ready.prefix(4)) { q in QuestRow(quest: q, time: progress.time) { path.append(.quest(q.id)) } }
                    if list.ready.count > 4 {
                        Button("See all \(list.ready.count)") { Feedback.tap(); path.append(.sideQuests) }
                            .font(.footnote.weight(.semibold)).frame(minHeight: 44)
                    }
                }
            }
        }
    }
}

/// Opening hours, with whether it's open at the time he gave.
struct HoursLine: View {
    @Environment(\.packStyle) private var style
    let hours: Hours
    let time: String?

    var body: some View {
        let open = Engine.inWindow(time, hours)
        Label(time == nil ? "Open \(hours.text)" : (open ? "Open now, until \(hours.to)" : "Opens at \(hours.from)"),
              systemImage: "clock")
            .font(.footnote.weight(.medium))
            .foregroundStyle(open ? style.accent : style.accent2)
    }
}

/// One side quest in a list: title, where, stars, and its hours.
struct QuestRow: View {
    @Environment(\.packStyle) private var style
    let quest: Quest
    var time: String?
    var note: String?
    let open: () -> Void

    var body: some View {
        Button { Feedback.tap(); open() } label: {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: quest.kind == "canvas" ? "scroll" : "person.wave.2")
                    .font(.footnote.weight(.light)).foregroundStyle(style.accent).frame(width: 20)
                VStack(alignment: .leading, spacing: 3) {
                    Text(quest.title).foregroundStyle(style.ink)
                    Text(note ?? quest.place ?? "").font(.footnote).foregroundStyle(style.dim).lineLimit(2)
                }
                Spacer(minLength: 8)
                if quest.missable { Image(systemName: "exclamationmark.circle").foregroundStyle(style.accent2) }
                Text(String(repeating: "•", count: max(1, min(quest.stars, 3))))
                    .font(.footnote).foregroundStyle(style.dim).frame(width: 28, alignment: .trailing)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
    }
}

/// The doomsday clock: day and time, changed with a tap.
struct ClockCard: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    let pack: Pack
    let progress: GameProgress

    var body: some View {
        let clock = pack.clock
        Card {
            HStack(alignment: .firstTextBaseline) {
                Eyebrow(text: "Day \(progress.day)")
                Spacer()
                if let clock { Text("\(max(clock.maxDays - progress.day, 0)) days left of \(clock.maxDays)").font(.footnote).foregroundStyle(style.dim) }
            }
            HStack(spacing: 10) {
                Stepper("Day \(progress.day)", value: dayBinding, in: 1...(clock?.extraDay ?? clock?.maxDays ?? 30))
                    .foregroundStyle(style.ink)
                Menu {
                    Button("I don't know") { setTime(nil) }
                    ForEach(0..<24, id: \.self) { h in Button(String(format: "%02d:00", h)) { setTime(String(format: "%02d:00", h)) } }
                } label: {
                    Label(progress.time ?? "Time?", systemImage: "clock").frame(minWidth: 90, minHeight: 44)
                }
            }
        }
    }

    private var dayBinding: Binding<Int> {
        Binding(get: { progress.day }, set: { v in Feedback.tap(); model.update(pack.id) { $0.day = v } })
    }

    private func setTime(_ t: String?) {
        Feedback.tap()
        model.update(pack.id) { $0.time = t }
    }
}

/// "Still the same?" for the stats that matter, answered with one tap.
struct StatsCheck: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    let loaded: LoadedPack

    var body: some View {
        let p = model.progress(loaded.id)
        let stale = p.statsCheckedAt.map { Date().timeIntervalSince($0) > 6 * 3600 } ?? true
        let filled = loaded.pack.stats.filter { p.stats[$0.id] != nil }
        if stale && !filled.isEmpty {
            Card {
                Eyebrow(text: "Still the same?")
                Text(filled.map { "\($0.label) \(p.stats[$0.id] ?? "")" }.joined(separator: " · ")).foregroundStyle(style.ink)
                HStack(spacing: 10) {
                    PackButton(title: "Yes", icon: "checkmark", filled: true) {
                        model.update(loaded.id) { $0.statsCheckedAt = Date() }
                    }
                    NavigationLink(value: Route.stats) {
                        Text("Update").frame(maxWidth: .infinity, minHeight: 48)
                            .background(style.panel, in: RoundedRectangle(cornerRadius: 12))
                    }
                    .simultaneousGesture(TapGesture().onEnded { Feedback.tap() })
                }
            }
        }
    }
}
