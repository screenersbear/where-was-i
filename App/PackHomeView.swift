import SwiftUI

/// The game's home, laid out like a page of a strategy guide: the book and title at the top, the
/// game's one big idea (Lightning Returns' doomsday clock, or the chapter for a story told in
/// chapters), what's next as a numbered step, the game's own log rebuilt, and the guide's contents.
struct PackHomeView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    let loaded: LoadedPack
    @Binding var path: [Route]
    /// The quest menu's tab, kept by the book so Rebirth's map can switch it.
    @Binding var logTab: String
    @State private var showAllRecap = false

    var body: some View {
        Group {
            // A pack dressed as its game gets the game's own quest menu; the rest keep the guide page.
            if style.lookKind != .plain { GameMenuHome(loaded: loaded, path: $path, tab: $logTab) } else { guideHome }
        }
        .packPage(loaded: loaded, page: "Home")
        // A game's menu draws its own top row with the way back in it (Lightning Returns' chevron beside the
        // doomsday clock, Rebirth's and Red Dead's shelf button beside the title), so no tall bar above it.
        .toolbar(style.lookKind != .plain ? Visibility.hidden : Visibility.automatic, for: .navigationBar)
        .toolbar {
            if style.lookKind == .plain {
                ToolbarItem(placement: .topBarLeading) {
                    Button { Feedback.tap(); model.backToShelf() } label: {
                        Label("Shelf", systemImage: "books.vertical").labelStyle(.titleAndIcon)
                            .font(.system(size: 15, weight: .regular))
                            .frame(minHeight: 44)
                    }
                    .accessibilityIdentifier("back-to-shelf")
                }
            }
        }
    }

    @ViewBuilder
    private var guideHome: some View {
        let pack = loaded.pack
        let engine = Engine(pack: pack)
        let progress = model.progress(pack.id)
        let next = engine.nextUp(progress)
        let recap = engine.previouslyOn(progress)
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HomeHeader(loaded: loaded)
                if pack.has("replay") { ModeSwitch(loaded: loaded) }
                if progress.isReplay {
                    ReplayHome(loaded: loaded, path: $path)
                } else if progress.isEmpty {
                    firstVisit
                } else {
                    if pack.has("clock") { DoomsdayDial(pack: pack, progress: progress) }
                    if pack.has("linear"), let chapter = engine.currentChapter(progress) {
                        ChapterHero(pack: pack, chapter: chapter, part: engine.partLabel(progress))
                    }
                    if let first = recap.first { recapBlock(first, more: Array(recap.dropFirst())) }
                    let choices = engine.otherStarts(progress)
                    if let step = next.first, !choices.isEmpty {
                        AreaChoiceCard(loaded: loaded, starts: [step] + choices, progress: progress, path: $path)
                    } else if let step = next.first { nextCard(step, progress: progress) }
                    if pack.stats.contains(where: { $0.kind == "number" }) { StatsCheck(loaded: loaded) }
                    DontMissCard(loaded: loaded, area: (next.first?.area)) { path.append(.hints) }
                }
                contents(progress)
                // The game's own log, rebuilt, in every mode: replay shows all of it, a first run only what he's found.
                GameLog(loaded: loaded)
            }
            .padding(20)
        }
    }

    private var firstVisit: some View {
        Card {
            Eyebrow(text: "Start here")
            Text("Answer a few quick questions and I'll show where you are and where to go next.")
                .font(style.title(19)).foregroundStyle(style.ink)
            PackButton(title: "Find my spot", icon: "location.viewfinder", filled: true) { path.append(.findSpot) }
                .accessibilityIdentifier("find-my-spot-start")
        }
    }

    /// "Previously": the last thing he did, set like a quote with a rule of the game's colour.
    private func recapBlock(_ first: Step, more: [Step]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Eyebrow(text: "Previously")
            HStack(alignment: .top, spacing: 14) {
                Rectangle().fill(style.accent).frame(width: 3)
                VStack(alignment: .leading, spacing: 8) {
                    Text(first.recap ?? first.title).font(style.title(18)).foregroundStyle(style.ink)
                    if showAllRecap {
                        ForEach(more) { s in Text(s.recap ?? s.title).font(.callout).foregroundStyle(style.dim) }
                    }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            if !more.isEmpty {
                Button(showAllRecap ? "SHOW LESS" : "SHOW EARLIER") {
                    Feedback.tap(); withAnimation(Motion.calm) { showAllRecap.toggle() }
                }
                .font(.system(size: 12, weight: .semibold)).tracking(1.2).foregroundStyle(style.accent)
                .frame(minHeight: 44)
                .accessibilityLabel(showAllRecap ? "Less" : "More")
            }
        }
    }

    private func nextCard(_ step: Step, progress: GameProgress) -> some View {
        let number = (loaded.pack.steps.firstIndex(of: step) ?? 0) + 1
        return Card {
            HStack(spacing: 12) {
                NumberBadge(text: "\(number)")
                Eyebrow(text: progress.active.contains(step.id) ? "You're on" : "Next up")
            }
            Text(step.title).font(style.title(26)).foregroundStyle(style.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text(placeLine(step).uppercased()).font(.system(size: 11, weight: .semibold)).tracking(1.2)
                .foregroundStyle(style.dim)
            if let hours = step.hours { HoursLine(hours: hours, time: progress.time) }
            if let first = step.directions.first { Text(first).foregroundStyle(style.ink) }
            if let warning = step.warning { PointOfNoReturn(text: warning) }
            VStack(spacing: 12) {
                PackButton(title: "Done, what's next", icon: "checkmark", filled: true) {
                    model.markDone(step.id, pack: loaded.pack)
                }
                .accessibilityIdentifier("done-next")
                PackButton(title: "Where is that?", icon: "map") { path.append(.step(step.id)) }
            }
            .padding(.top, 4)
        }
    }

    private func placeLine(_ step: Step) -> String {
        let area = loaded.pack.area(step.area)?.name ?? step.area
        return [area, step.place].compactMap { $0 }.joined(separator: " · ")
    }

    /// The guide's contents, numbered like a strategy guide's chapters.
    private func contents(_ progress: GameProgress) -> some View {
        var rows: [(title: String, note: String, id: String, route: Route)] = []
        if progress.isReplay {
            rows.append(("What I've done", "Tick what you finished before", "replay-check", .replayCheck))
            rows.append(("Everything I missed", "Grouped by where it is", "Everything I missed", .missed))
        } else {
            rows.append(("Find my spot", "A few taps to place you", "find-my-spot", .findSpot))
        }
        rows.append(("All progress", "Tick off what you've done, area by area", "Side quests and progress", .sideQuests))
        rows.append(("Ask a question", "By voice or typing", "Ask a question", .ask))
        if loaded.pack.hasMaps { rows.append(("Quest map", "Where each quest is, and what's open", "open-map", .map(nil))) }
        if loaded.pack.facts.contains(where: { $0.title != nil }) || loaded.pack.difficulties != nil {
            let level = progress.difficulty.map { "Set for \($0)" } ?? "Getting stronger, time, shops, fights"
            rows.append(("How the game works", level, "how-it-works", .howItWorks))
        }
        if !(loaded.pack.guides ?? []).isEmpty {
            rows.append(("Bosses and builds", "How to beat each fight, what to equip", "bosses-and-builds", .guides))
        }
        if !(loaded.pack.hints ?? []).isEmpty {
            rows.append(("Don't miss", "Hidden fights, missables, places to come back to", "dont-miss-page", .hints))
        }
        rows.append(("My stats", "Kept for the next time", "My stats", .stats))
        return VStack(alignment: .leading, spacing: 0) {
            Eyebrow(text: "Contents").padding(.bottom, 4)
            ForEach(rows.indices, id: \.self) { i in
                IndexRow(number: i + 1, title: rows[i].title, note: rows[i].note, id: rows[i].id) { path.append(rows[i].route) }
            }
        }
        .padding(.top, 4)
    }
}
