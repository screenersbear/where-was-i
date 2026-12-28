import SwiftUI

/// Find my spot for a game that goes by worlds: he picks the world he's in, which visit it is when the story
/// comes back to it, and what's happening there. A tap on that places him, everything before it done.
struct WorldSpot: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    let loaded: LoadedPack
    let words: StoryWords
    var placed: () -> Void
    @State private var world: String?
    @State private var visit: Int?

    private var pack: Pack { loaded.pack }
    private var engine: Engine { Engine(pack: pack) }

    var body: some View {
        let visits = world.map { engine.visits(to: $0) } ?? []
        VStack(alignment: .leading, spacing: 18) {
            Card {
                Eyebrow(text: words.ask)
                if let help = words.help {
                    Text(help).font(.callout).foregroundStyle(style.dim).fixedSize(horizontal: false, vertical: true)
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 2), spacing: 8) {
                    ForEach(engine.storyWorlds()) { area in
                        choice(area.name, on: world == area.id, id: "world-\(area.id)") {
                            world = area.id
                            let found = engine.visits(to: area.id)
                            visit = found.count == 1 ? found[0].id : nil
                        }
                    }
                }
            }
            if visits.count > 1 {
                Card {
                    Eyebrow(text: "You go there \(visits.count) times. Which is this?")
                    ForEach(visits) { v in
                        choice(pack.chapterName(v.id), under: v.chapter.cue, on: visit == v.id, id: "visit-\(v.id)") { visit = v.id }
                    }
                }
            }
            if let v = visits.first(where: { $0.id == visit }) { scenes(v) }
        }
        .onAppear(perform: startWhereHeIs)
    }

    /// What happens in this visit, in order: the place, the boss if there's one, and what it looks like.
    private func scenes(_ v: Engine.Visit) -> some View {
        Card {
            Eyebrow(text: "What are you doing there?")
            Text("Tap the one you're on. Everything before it counts as done.")
                .font(.footnote).foregroundStyle(style.dim).fixedSize(horizontal: false, vertical: true)
            ForEach(v.steps) { step in
                Button { place(on: step) } label: {
                    HStack(alignment: .top, spacing: 12) {
                        if let image = loaded.picture(for: step) {
                            Image(uiImage: image).resizable().scaledToFill().frame(width: 96, height: 64).clipped()
                                .clipShape(GuideShape())
                                .accessibilityHidden(true)
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text(step.place ?? step.title).font(.body.weight(.semibold)).foregroundStyle(style.ink)
                            if let boss = step.boss { Text("Boss: \(boss)").font(.callout).foregroundStyle(style.accent) }
                            if let scene = step.scene { Text(scene).font(.footnote).foregroundStyle(style.dim) }
                        }
                        .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                    }
                    .padding(10).frame(minHeight: 48)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("scene-\(step.id)")
            }
            if let last = v.steps.last {
                PackButton(title: "I've finished this visit", icon: "checkmark") { place(on: engine.partAfter(last)) }
                    .accessibilityIdentifier("visit-finished")
            }
        }
    }

    private func choice(_ name: String, under: String? = nil, on: Bool, id: String, _ action: @escaping () -> Void) -> some View {
        Button { Feedback.tap(); withAnimation(Motion.quick) { action() } } label: {
            VStack(spacing: 2) {
                Text(name).font(.callout.weight(.medium)).foregroundStyle(on ? style.ground : style.ink)
                if let under { Text(under).font(.footnote).foregroundStyle(on ? style.ground : style.dim) }
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 8).padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(on ? style.accent : style.ground.opacity(0.4), in: GuideShape())
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityIdentifier(id)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func startWhereHeIs() {
        let progress = model.progress(pack.id)
        guard world == nil, !progress.isEmpty, let step = engine.storyStep(progress) else { return }
        world = step.area
        visit = step.chapter
    }

    private func place(on step: Step?) {
        model.applySpot(engine.spot(on: step), time: nil, pack: pack)
        Feedback.success()
        placed()
    }
}
