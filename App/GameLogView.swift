import SwiftUI

/// The game's own log, rebuilt: the same tabs the game uses (Lightning Returns' main quests, side quests and
/// Canvas of Prayers; Rebirth region by region), each entry with what the game leaves out: where, what to do
/// first, what it needs and whether it can be missed. Every entry has its own Ask.
struct GameLog: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    @Environment(\.openRoute) private var openRoute
    let loaded: LoadedPack
    @State private var tab = ""
    @State private var region = ""
    @State private var openLater: Set<String> = []
    @State private var asking: LogEntry?

    private var pack: Pack { loaded.pack }

    var body: some View {
        let progress = model.progress(pack.id)
        let engine = Engine(pack: pack)
        let layout = pack.logLayout
        let current = layout.tabs.first { $0.id == tab } ?? layout.tabs.first
        // No region picked: follow where he is now, so the log moves with him after Find my spot.
        let chapterArea = engine.currentChapter(progress).flatMap { pack.chapter($0)?.area }
        let here = engine.nextUp(progress).first?.area ?? chapterArea ?? pack.areas.first?.id ?? ""
        VStack(alignment: .leading, spacing: 16) {
            let started = engine.logStarted(progress)
            if !started.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    Eyebrow(text: "On your log now (\(started.count))")
                    ForEach(started) { e in row(e, id: e.isStory ? "step-\(e.id)" : "quest-\(e.id)", progress: progress) }
                }
            }
            Text("Your log").font(style.title(26)).foregroundStyle(style.ink)
                .accessibilityAddTraits(.isHeader)
            strip(layout.tabs.map { ($0.id, $0.title) }, selection: current?.id ?? "", id: "log-tab") { tab = $0 }
            if let current {
                let regional = layout.regions == true && !current.show.contains("story")
                let reached = engine.reachedAreas(progress)
                let areas = pack.areas.filter { a in
                    (reached?.contains(a.id) ?? true) && pack.quests.contains { $0.area == a.id && current.show.contains($0.kind) }
                }
                let want = region.isEmpty ? here : region
                let picked = areas.contains { $0.id == want } ? want : areas.first?.id ?? ""
                if regional {
                    strip(areas.map { ($0.id, $0.name) }, selection: picked, id: "log-region", small: true) { region = $0 }
                }
                let groups = engine.log(current, progress, region: regional ? picked : nil)
                if groups.isEmpty {
                    Text("Nothing here yet.").foregroundStyle(style.dim)
                }
                ForEach(groups) { group in section(group, progress: progress) }
            }
        }
        .onChange(of: progress.updatedAt) { region = "" }
        .sheet(item: $asking) { entry in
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
            .preferredColorScheme(.dark)
        }
    }

    // MARK: Tabs and regions, like the index tabs on a printed guide

    private func strip(_ options: [(String, String)], selection: String, id: String, small: Bool = false,
                       pick: @escaping (String) -> Void) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(options, id: \.0) { option in
                    let on = option.0 == selection
                    Button { Feedback.tap(); withAnimation(Motion.calm) { pick(option.0) } } label: {
                        Text(small ? option.1 : option.1.uppercased())
                            .font(small ? .callout.weight(.medium) : .system(size: 13, weight: .bold))
                            .tracking(small ? 0 : 1.2)
                            .padding(.horizontal, 14).frame(minHeight: 44)
                            .foregroundStyle(on ? style.ground : style.ink)
                            .background(on ? (small ? style.ink : style.accent) : style.panel, in: GuideShape())
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityIdentifier("\(id)-\(option.0)")
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
    }

    // MARK: One area, chain or chapter of the log

    private func section(_ group: LogGroup, progress: GameProgress) -> some View {
        let now = group.entries.filter { $0.state == .started || $0.state == .open }
        let later = group.entries.filter { $0.state == .later }
        let finished = group.entries.filter { $0.state == .done }
        let done = finished.count
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Eyebrow(text: group.title)
                Spacer()
                Text("\(done) / \(group.entries.count + group.hidden) done").font(.footnote).foregroundStyle(style.dim)
            }
            ForEach(now) { e in row(e, id: "log-\(e.id)", progress: progress) }
            if group.hidden > 0 {
                Text(group.hidden == 1 ? "1 more step further on, kept hidden." : "\(group.hidden) more steps further on, kept hidden.")
                    .font(.footnote).foregroundStyle(style.dim).padding(.vertical, 10)
            }
            fold(finished, key: "done-\(group.id)", closed: "DONE (\(finished.count))", open: "HIDE DONE", progress: progress)
            fold(later, key: "later-\(group.id)", closed: "OPENS LATER (\(later.count))", open: "HIDE WHAT OPENS LATER", progress: progress)
        }
    }

    /// A folded part of a group: tap to show or hide it. The words swap at once, never two labels on top of each other.
    @ViewBuilder
    private func fold(_ entries: [LogEntry], key: String, closed: String, open: String, progress: GameProgress) -> some View {
        if !entries.isEmpty {
            let shown = openLater.contains(key)
            Button {
                Feedback.tap()
                withAnimation(Motion.calm) { if shown { openLater.remove(key) } else { openLater.insert(key) } }
            } label: {
                Text(shown ? open : closed)
                    .font(.system(size: 12, weight: .semibold)).tracking(1.2).foregroundStyle(style.accent)
                    .frame(minHeight: 44)
                    .contentTransition(.identity)
            }
            .accessibilityIdentifier(key)
            if shown { ForEach(entries) { e in row(e, id: "log-\(e.id)", progress: progress) } }
        }
    }

    // MARK: One entry

    private func row(_ e: LogEntry, id: String, progress: GameProgress) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Button { Feedback.tap(); openRoute(e.isStory ? .step(e.id) : .quest(e.id)) } label: {
                HStack(alignment: .top, spacing: 12) {
                    Rectangle().fill(rule(e)).frame(width: 3).frame(minHeight: 34)
                    details(e, progress: progress)
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
            .accessibilityIdentifier(id)
            if e.state != .later {
                Button { Feedback.tap(); asking = e } label: {
                    Text("ASK").font(.system(size: 11, weight: .bold)).tracking(1.2).foregroundStyle(style.accent)
                        .frame(width: 48, height: 44)
                        .overlay(GuideShape(radius: 3).strokeBorder(style.accent.opacity(0.6), lineWidth: 1).padding(6))
                }
                .buttonStyle(PressStyle())
                .padding(.top, 4)
                .accessibilityLabel("Ask about \(e.title)")
                .accessibilityIdentifier("ask-\(id)")
            } else {
                Color.clear.frame(width: 48, height: 44).accessibilityHidden(true)   // keeps rows lined up
            }
        }
        .ruled(style.ink)
    }

    private func details(_ e: LogEntry, progress: GameProgress) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(e.title).font(style.title(17))
                    .foregroundStyle(e.state == .done || e.state == .later ? style.dim : style.ink)
                    .multilineTextAlignment(.leading)
                tag(e)
            }
            if !e.whereText.isEmpty {
                Text(e.whereText.uppercased()).font(.system(size: 10, weight: .semibold)).tracking(1)
                    .foregroundStyle(style.dim)
            }
            if let next = e.next {
                Text("**First:** \(next)").font(.footnote).foregroundStyle(style.ink)
                    .lineLimit(3).multilineTextAlignment(.leading)
            }
            if let needs = e.needs {
                Text(needs).font(.footnote).foregroundStyle(style.dim).multilineTextAlignment(.leading)
            }
            if let hours = e.hours {
                if e.isStory { HoursLine(hours: hours, time: progress.time) }
                else { GiverHours(giver: nil, hours: hours, time: progress.time) }
            }
            if let missable = e.missable {
                Text("MISSABLE · \(missable.uppercased())").font(.system(size: 10, weight: .bold)).tracking(1)
                    .foregroundStyle(style.accent2)
            }
        }
    }

    private func rule(_ e: LogEntry) -> Color {
        switch e.state {
        case .started: return style.accent
        case .open: return e.kind == "canvas" ? style.accent2 : style.ink.opacity(0.5)
        case .later, .done: return style.dim.opacity(0.4)
        }
    }

    @ViewBuilder
    private func tag(_ e: LogEntry) -> some View {
        switch e.state {
        case .started:
            Text(e.isStory ? "ON IT" : "STARTED").font(.system(size: 9, weight: .bold)).tracking(1.2)
                .foregroundStyle(style.ground).padding(.horizontal, 5).padding(.vertical, 2)
                .background(style.accent, in: GuideShape(radius: 2))
        case .done:
            Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(style.accent)
                .accessibilityLabel("Done")
        case .open, .later:
            EmptyView()
        }
    }
}
