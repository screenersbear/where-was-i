import SwiftUI

/// Side quests by area (what he can do now, what opens later), and a page tracking all of them.
struct SideQuestsView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    let loaded: LoadedPack
    @State private var tab = "nearby"
    @State private var area = ""
    @State private var kind = "all"

    private var pack: Pack { loaded.pack }
    private var hasCanvas: Bool { pack.quests.contains { $0.kind == "canvas" } }

    var body: some View {
        let progress = model.progress(pack.id)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Picker("View", selection: $tab.withTap) {
                    Text("Nearby").tag("nearby")
                    Text("All progress").tag("all")
                }
                .pickerStyle(.segmented)
                .frame(minHeight: 44)
                if hasCanvas {
                    Picker("Kind", selection: $kind.withTap) {
                        Text("Everything").tag("all")
                        Text("Side quests").tag("side")
                        Text("Canvas").tag("canvas")
                    }
                    .pickerStyle(.segmented)
                    .frame(minHeight: 44)
                }
                if tab == "nearby" { nearby(progress) } else { all(progress) }
            }
            .padding(20)
        }
        .navigationTitle("Side quests")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if area.isEmpty {
                area = Engine(pack: pack).nextUp(progress).first?.area ?? pack.areas.first?.id ?? ""
            }
        }
    }

    private func keep(_ q: Quest) -> Bool { kind == "all" || q.kind == kind }

    private func nearby(_ progress: GameProgress) -> some View {
        let engine = Engine(pack: pack)
        let list = engine.sideQuests(progress, area: area)
        let areasWithQuests = pack.areas.filter { a in pack.quests.contains { $0.area == a.id } }
        return VStack(alignment: .leading, spacing: 16) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(areasWithQuests) { a in
                        Button { Feedback.tap(); withAnimation(Motion.calm) { area = a.id } } label: {
                            Text(a.name).font(.callout.weight(.medium)).padding(.horizontal, 14).frame(minHeight: 44)
                                .foregroundStyle(area == a.id ? style.ground : style.ink)
                                .background(area == a.id ? style.accent : style.panel, in: Capsule())
                        }
                        .buttonStyle(PressStyle())
                    }
                }
            }
            let ready = list.ready.filter(keep)
            Card {
                Eyebrow(text: "You can do these now (\(ready.count))")
                if ready.isEmpty { Text("Nothing open here right now.").foregroundStyle(style.dim) }
                ForEach(ready) { q in QuestRow(quest: q, time: progress.time) { open(q) } }
            }
            let later = list.later.filter { keep($0.quest) }
            if !later.isEmpty {
                Card {
                    Eyebrow(text: "Later (\(later.count))")
                    ForEach(later) { item in
                        QuestRow(quest: item.quest, note: engine.describe(item.reason)) { open(item.quest) }
                            .opacity(0.75)
                    }
                }
            }
        }
    }

    private func all(_ progress: GameProgress) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            let quests = pack.quests.filter(keep)
            let doneCount = quests.filter { progress.done.contains($0.id) }.count
            Card {
                Eyebrow(text: "All areas")
                Text("\(doneCount) of \(quests.count) done").font(style.title(24)).foregroundStyle(style.ink)
                ProgressView(value: Double(doneCount), total: Double(max(quests.count, 1))).tint(style.accent)
            }
            ForEach(pack.areas) { a in
                let inArea = quests.filter { $0.area == a.id }
                if !inArea.isEmpty {
                    Card {
                        HStack {
                            Eyebrow(text: a.name)
                            Spacer()
                            Text("\(inArea.filter { progress.done.contains($0.id) }.count) / \(inArea.count)")
                                .font(.footnote).foregroundStyle(style.dim)
                        }
                        ForEach(inArea.sorted { $0.title < $1.title }) { q in
                            HStack(spacing: 6) {
                                Button {
                                    Feedback.tap()
                                    if progress.done.contains(q.id) { model.undoDone(q.id, pack: pack) } else { model.markDone(q.id, pack: pack) }
                                } label: {
                                    Image(systemName: progress.done.contains(q.id) ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(progress.done.contains(q.id) ? style.accent : style.dim)
                                        .frame(width: 44, height: 44)
                                }
                                .accessibilityLabel(progress.done.contains(q.id) ? "Mark \(q.title) not done" : "Mark \(q.title) done")
                                QuestRow(quest: q, note: q.chain) { open(q) }
                            }
                        }
                    }
                }
            }
        }
    }

    @Environment(\.openRoute) private var openRoute
    private func open(_ q: Quest) { openRoute(.quest(q.id)) }
}

/// Lets a page push another page without being handed the navigation path.
struct OpenRouteAction {
    var action: (Route) -> Void = { _ in }
    func callAsFunction(_ route: Route) { action(route) }
}

extension EnvironmentValues {
    @Entry var openRoute = OpenRouteAction()
}

extension Binding where Value: Equatable {
    /// The same binding, with a tap felt on every change.
    var withTap: Binding<Value> {
        Binding(get: { wrappedValue }, set: { v in
            if v != wrappedValue { Feedback.tap() }
            wrappedValue = v
        })
    }
}
