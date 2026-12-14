import SwiftUI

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
