import SwiftUI

/// The game's home, laid out like a page of a strategy guide: the book and title at the top, the
/// game's one big idea (Lightning Returns' doomsday clock, or the chapter for a story told in
/// chapters), what's next as a numbered step, side quests nearby, and the guide's contents.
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
                        ChapterHero(pack: pack, chapter: chapter)
                    }
                    if let first = recap.first { recapBlock(first, more: Array(recap.dropFirst())) }
                    if let step = next.first { nextCard(step, progress: progress) }
                    if pack.stats.contains(where: { $0.kind == "number" }) { StatsCheck(loaded: loaded) }
                    StartedQuests(loaded: loaded, limit: 5) { q in path.append(.quest(q.id)) }
                    nearby(engine: engine, progress: progress, area: next.first?.area)
                }
                contents(progress)
            }
            .padding(20)
        }
        .packPage(loaded: loaded, page: "Home")
        .toolbar {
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

    @ViewBuilder
    private func nearby(engine: Engine, progress: GameProgress, area: String?) -> some View {
        if let area {
            let list = engine.sideQuests(progress, area: area)
            if !list.ready.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Eyebrow(text: "Nearby in \(loaded.pack.area(area)?.name ?? area)")
                    ForEach(list.ready.prefix(4)) { q in
                        QuestRow(quest: q, time: progress.time, started: progress.active.contains(q.id)) { path.append(.quest(q.id)) }
                    }
                    if list.ready.count > 4 {
                        Button("SEE ALL \(list.ready.count)") { Feedback.tap(); path.append(.sideQuests) }
                            .font(.system(size: 12, weight: .semibold)).tracking(1.2).foregroundStyle(style.accent)
                            .frame(minHeight: 44)
                            .accessibilityLabel("See all \(list.ready.count)")
                    }
                }
            }
        }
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
        rows.append(("Side quests and progress", "What's open, what's locked, how far you are", "Side quests and progress", .sideQuests))
        rows.append(("Ask a question", "By voice or typing", "Ask a question", .ask))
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
