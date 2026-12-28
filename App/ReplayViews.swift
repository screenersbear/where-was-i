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
    @Environment(\.packStyle) var style
    let loaded: LoadedPack
    @Binding var path: [Route]
    /// A tap on the chapter opens its main story parts in the log. nil leaves the chapter plain.
    var onChapter: (() -> Void)? = nil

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
                    let part = engine.partLabel(progress)
                    if let onChapter {
                        Button(action: onChapter) { chapterTitle(pack, n, chapter.title, part, opens: true) }
                            .buttonStyle(PressStyle())
                            .accessibilityIdentifier("chapter-card")
                            .accessibilityHint("Opens this chapter's main story")
                    } else {
                        chapterTitle(pack, n, chapter.title, part, opens: false)
                    }
                    if part != nil {
                        HStack(spacing: 10) {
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
                    Eyebrow(text: progress.replayChapter == nil ? "You can do now" : "In this \(pack.storyUnit)")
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

extension ReplayHome {
    /// The chapter he loaded and the part he's on, with a chevron when a tap opens its main story.
    func chapterTitle(_ pack: Pack, _ n: Int, _ title: String, _ part: String?, opens: Bool) -> some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(pack.chapterName(n)): \(title)").font(style.title(24)).foregroundStyle(style.ink)
                    .multilineTextAlignment(.leading)
                if let part {
                    Text(part).font(.callout.weight(.semibold)).foregroundStyle(style.ink)
                        .accessibilityIdentifier("part-label")
                }
            }
            Spacer(minLength: 4)
            if opens {
                Image(systemName: "chevron.right").font(.system(size: 14, weight: .medium))
                    .foregroundStyle(style.dim).accessibilityHidden(true)
            }
        }
        .contentShape(Rectangle())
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
