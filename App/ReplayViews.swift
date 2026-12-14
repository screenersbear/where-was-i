import SwiftUI

/// "First playthrough" or "Replaying": for games he can finish and go back to with Chapter Select.
struct ModeSwitch: View {
    @EnvironmentObject var model: AppModel
    let loaded: LoadedPack

    var body: some View {
        let replay = model.progress(loaded.id).isReplay
        GuideTabs(options: [(false, "First playthrough"), (true, "Replaying")], selection: Binding(get: { replay }, set: { model.setReplay($0, pack: loaded.pack) }), id: "mode-switch")
    }
}

/// Home in replay mode: the chapter he loaded and the first few things he missed that he can do there.
struct ReplayHome: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    let loaded: LoadedPack
    @Binding var path: [Route]

    var body: some View {
        let pack = loaded.pack
        let engine = Engine(pack: pack)
        let progress = model.progress(pack.id)
        let missed = engine.missed(progress)
        let openNow = missed.flatMap(\.items).filter(\.openNow)
        let total = missed.reduce(0) { $0 + $1.items.count }
        VStack(alignment: .leading, spacing: 16) {
            Card {
                Eyebrow(text: "Replaying")
                if let n = progress.replayChapter, let chapter = pack.chapter(n) {
                    Text("\(pack.chapterName(n)): \(chapter.title)").font(style.title(24)).foregroundStyle(style.ink)
                    if let part = engine.partLabel(progress) {
                        HStack(spacing: 10) {
                            Text(part).font(.callout.weight(.semibold)).foregroundStyle(style.ink)
                                .accessibilityIdentifier("part-label")
                            if let next = engine.storyStep(progress).flatMap({ on in
                                engine.chapterSteps(n).first { $0.order > on.order } }) {
                                Button { Feedback.tap(); model.setPart(next.id, pack: pack) } label: {
                                    Label("Next part", systemImage: "forward.end").font(.callout.weight(.semibold))
                                        .foregroundStyle(style.lookKind == .plain ? style.accent : LookText.headInk(style))
                                        .frame(minHeight: 44)
                                }
                                .buttonStyle(PressStyle())
                                .accessibilityIdentifier("replay-next-part")
                            }
                        }
                    }
                } else {
                    Text("After the credits").font(style.title(24)).foregroundStyle(style.ink)
                }
                ChapterSwitchLink(loaded: loaded)
                Text(total == 0 ? "You've done everything this guide knows about."
                     : "\(total) things left across the game. Spoilers are relaxed, since you know the story.")
                    .font(.callout).foregroundStyle(style.dim)
            }
            if progress.counts == nil && progress.done.allSatisfy({ pack.step($0) != nil }) {
                Card {
                    Eyebrow(text: "Start here")
                    Text("Tell me which side quests and extras you've already done, and I'll list only what you missed.")
                        .foregroundStyle(style.ink)
                    PackButton(title: "What I've done", icon: "checklist", filled: true) { path.append(.replayCheck) }
                }
            }
            if !openNow.isEmpty {
                Card {
                    Eyebrow(text: progress.replayChapter == nil ? "You can do now" : "In this chapter")
                    ForEach(openNow.prefix(5)) { item in MissedRow(item: item) { path.append(.quest(item.id)) } }
                    if openNow.count > 5 {
                        Button("See all \(openNow.count)") { Feedback.tap(); path.append(.missed) }
                            .font(.footnote.weight(.semibold)).frame(minHeight: 44)
                    }
                }
            }
        }
    }
}

struct MissedRow: View {
    @Environment(\.packStyle) private var style
    let item: Engine.Missed
    let open: () -> Void

    var body: some View {
        Button { Feedback.tap(); open() } label: {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.quest.title).foregroundStyle(style.ink).multilineTextAlignment(.leading)
                    Text(line).font(.footnote).foregroundStyle(style.dim).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.footnote).foregroundStyle(style.dim)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
    }

    private var line: String {
        var parts = [item.quest.category ?? (item.quest.kind == "side" ? "Side quest" : item.quest.kind.capitalized)]
        if let count = item.quest.count { parts.append("\(item.left) of \(count) left") }
        if item.blocked { parts.append("needs another quest first") }
        parts.append(item.hint)
        return parts.joined(separator: " · ")
    }
}

/// Everything he hasn't done, by region, with where to go in Chapter Select.
struct MissedView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    @Environment(\.openRoute) private var openRoute
    let loaded: LoadedPack
    @State private var kind = "all"

    var body: some View {
        let engine = Engine(pack: loaded.pack)
        let missed = engine.missed(model.progress(loaded.id))
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                GuideTabs(options: [("all", "Everything"), ("side", "Side quests"), ("world", "World")], selection: $kind, id: "kind-tabs")
                ForEach(missed) { group in
                    let items = group.items.filter(keep)
                    if !items.isEmpty {
                        Card {
                            Eyebrow(text: "\(group.area.name) · \(items.count) left")
                            ForEach(items) { item in MissedRow(item: item) { openRoute(.quest(item.id)) } }
                        }
                    }
                }
                if missed.isEmpty {
                    Text("Nothing left. That's everything this guide knows about.").foregroundStyle(style.ink)
                } else if !missed.contains(where: { $0.items.contains(where: keep) }) {
                    Text(kind == "side" ? "No side quests left. Pick Everything to see the rest."
                                        : "Nothing left out in the world. Pick Everything to see the rest.")
                        .foregroundStyle(style.ink)
                }
            }
            .padding(20)
        }
        .navigationTitle("What I missed")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func keep(_ item: Engine.Missed) -> Bool {
        switch kind {
        case "side": return item.quest.isSideQuest
        case "world": return !item.quest.isSideQuest
        default: return true
        }
    }
}

/// Replay check-in: the chapter he loaded, then a tick or a count for everything he has done.
/// The game's own menus show most of this (the side quest list, the map's intel, the play log).
struct ReplayCheckView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    let loaded: LoadedPack
    @Binding var path: [Route]
    @State private var chapter: Int?
    @State private var done: Set<String> = []
    @State private var counts: [String: Int] = [:]
    @State private var area = ""

    private var pack: Pack { loaded.pack }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("What I've done").font(style.title(30)).foregroundStyle(style.ink)
                chapterCard
                areaPicker
                ForEach(groups) { group in
                    Card {
                        Eyebrow(text: group.title)
                        ForEach(group.quests) { q in row(q) }
                    }
                }
                Text("Tip: the side quest list in the game's menu and the map's World Intel show what's finished.")
                    .font(.footnote).foregroundStyle(style.dim)
                PackButton(title: "Show what I missed", icon: "sparkle.magnifyingglass", filled: true) { finish() }
                    .accessibilityIdentifier("show-missed")
            }
            .padding(20)
        }
        .navigationTitle("What I've done")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: loadPrevious)
    }

    private var chapterCard: some View {
        Card {
            Eyebrow(text: "Which chapter have you loaded?")
            chip("After the credits", selected: chapter == nil) { chapter = nil }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 5), spacing: 8) {
                ForEach(pack.chapters ?? []) { c in
                    chip("\(c.number)", selected: chapter == c.number) { chapter = c.number }
                        .accessibilityIdentifier("chapter-\(c.number)")
                }
            }
        }
    }

    private func chip(_ text: String, selected: Bool, _ action: @escaping () -> Void) -> some View {
        Button { Feedback.tap(); action() } label: {
            Text(text).font(.callout.weight(.medium)).lineLimit(2).minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, minHeight: 44)
                .foregroundStyle(selected ? style.ground : style.ink)
                .background(selected ? style.accent : style.ground.opacity(0.4), in: GuideShape())
        }
        .buttonStyle(PressStyle())
    }

    private var areaPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(areasWithQuests) { a in
                    Button { Feedback.tap(); withAnimation(Motion.calm) { area = a.id } } label: {
                        Text(a.name).font(.callout.weight(.medium)).padding(.horizontal, 14).frame(minHeight: 44)
                            .foregroundStyle(area == a.id ? style.ground : style.ink)
                            .background(area == a.id ? style.accent : style.panel, in: GuideShape())
                    }
                    .buttonStyle(PressStyle())
                }
            }
        }
    }

    private var areasWithQuests: [Area] { pack.areas.filter { a in pack.quests.contains { $0.area == a.id } } }

    /// Side quests first, then each kind of world extra, in the area he picked.
    struct Group: Identifiable {
        var title: String
        var quests: [Quest]
        var id: String { title }
    }

    private var groups: [Group] {
        let inArea = pack.quests.filter { $0.area == area }.sorted { $0.title.lowercased() < $1.title.lowercased() }
        var out: [Group] = []
        let side = inArea.filter(\.isSideQuest)
        if !side.isEmpty { out.append(Group(title: "Side quests", quests: side)) }
        let world = inArea.filter { !$0.isSideQuest }
        var seen: [String] = []
        for q in world where !seen.contains(q.category ?? q.kind) { seen.append(q.category ?? q.kind) }
        for name in seen { out.append(Group(title: name, quests: world.filter { ($0.category ?? $0.kind) == name })) }
        return out
    }

    @ViewBuilder
    private func row(_ q: Quest) -> some View {
        if let total = q.count {
            let have = counts[q.id] ?? 0
            HStack {
                Text(q.title).foregroundStyle(style.ink)
                Spacer(minLength: 8)
                Stepper("\(have) of \(total)", value: Binding(get: { have }, set: { Feedback.tap(); counts[q.id] = $0 }),
                        in: 0...total)
                    .fixedSize()
                    .foregroundStyle(style.ink)
            }
            .frame(minHeight: 44)
        } else {
            Button {
                Feedback.tap()
                if done.contains(q.id) { done.remove(q.id) } else { done.insert(q.id) }
            } label: {
                HStack {
                    Image(systemName: done.contains(q.id) ? "checkmark.square.fill" : "square")
                        .foregroundStyle(done.contains(q.id) ? style.accent : style.dim)
                    Text(q.title).foregroundStyle(style.ink).multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
            .accessibilityIdentifier("tick-\(q.id)")
        }
    }

    private func loadPrevious() {
        let p = model.progress(pack.id)
        chapter = p.replayChapter
        done = p.done.filter { pack.quest($0) != nil }
        counts = p.counts ?? [:]
        for q in pack.quests where done.contains(q.id) {   // older saves ticked a group without its count
            if let total = q.count, (counts[q.id] ?? 0) < total { counts[q.id] = total }
        }
        if area.isEmpty { area = areasWithQuests.first?.id ?? "" }
    }

    private func finish() {
        var finished = done
        for q in pack.quests {
            guard let total = q.count else { continue }
            if (counts[q.id] ?? 0) >= total { finished.insert(q.id) } else { finished.remove(q.id) }
        }
        model.applyReplay(chapter: chapter, done: finished, counts: counts, pack: pack)
        Feedback.success()
        path.removeAll()
        path.append(.missed)
    }
}
