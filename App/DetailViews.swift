import SwiftUI

/// A main-story step: where to go and who you'll meet. Never what happens.
struct StepDetailView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    let loaded: LoadedPack
    let id: String
    @Binding var path: [Route]

    var body: some View {
        let pack = loaded.pack
        let progress = model.progress(pack.id)
        ScrollView {
            if let step = pack.step(id) {
                VStack(alignment: .leading, spacing: 16) {
                    if let part = step.part { Eyebrow(text: "Main quest \(part)") }
                    Text(step.title).font(style.title(30)).foregroundStyle(style.ink)
                    if let image = loaded.picture(for: step) {
                        Image(uiImage: image).resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    Card {
                        FactRow(label: "Where", value: [pack.area(step.area)?.name, step.place].compactMap { $0 }.joined(separator: " · "))
                        if let hours = step.hours { HoursLine(hours: hours, time: progress.time) }
                        if let day = step.fromDay { FactRow(label: "From", value: "Day \(day)") }
                        if !step.meet.isEmpty { FactRow(label: "You'll meet", value: step.meet.joined(separator: ", ")) }
                        if let boss = step.boss { FactRow(label: "Fight", value: boss) }
                    }
                    Directions(lines: step.directions)
                    if step.differ { SourcesDiffer() }
                    if progress.done.contains(step.id) {
                        PackButton(title: "Not done after all", icon: "arrow.uturn.backward") { model.undoDone(step.id, pack: pack) }
                    } else {
                        PackButton(title: "Done, what's next", icon: "checkmark", filled: true) {
                            model.markDone(step.id, pack: pack)
                            path.removeAll()
                        }
                    }
                }
                .padding(20)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// A side quest or Canvas request, with how it ties into a bigger chain.
struct QuestDetailView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    let loaded: LoadedPack
    let id: String

    var body: some View {
        let pack = loaded.pack
        let progress = model.progress(pack.id)
        let engine = Engine(pack: pack)
        ScrollView {
            if let q = pack.quest(id) {
                VStack(alignment: .leading, spacing: 16) {
                    Eyebrow(text: q.kind == "canvas" ? "Canvas of Prayers" : "Side quest")
                    Text(q.title).font(style.title(30)).foregroundStyle(style.ink)
                    if let reason = engine.lockReason(q, progress) {
                        Label("Not yet: \(engine.describe(reason))", systemImage: "lock").foregroundStyle(style.accent2)
                    }
                    if q.missable {
                        Label("Missable: it can close for good.", systemImage: "exclamationmark.circle").foregroundStyle(style.accent2)
                    }
                    Card {
                        FactRow(label: "Where", value: [pack.area(q.area)?.name, q.place].compactMap { $0 }.joined(separator: " · "))
                        if let giver = q.giver { FactRow(label: "From", value: giver) }
                        if let hours = q.hours { HoursLine(hours: hours, time: progress.time) }
                        if let days = q.days, days.from != nil || days.to != nil {
                            FactRow(label: "Days", value: dayText(days))
                        }
                        if let text = q.requiresText, !text.isEmpty { FactRow(label: "Opens", value: text) }
                        FactRow(label: "Difficulty", value: ["Easy", "Medium", "Hard"][max(0, min(q.stars, 3) - 1)])
                        if let fight = q.fight, let enemy = fight.enemy {
                            FactRow(label: "Fight", value: [enemy, fight.note].compactMap { $0 }.joined(separator: ". "))
                        }
                        if let reward = q.reward { FactRow(label: "Reward", value: reward) }
                    }
                    if let note = q.chainNote ?? q.chain.map({ "Part of \($0)." }) {
                        Card {
                            Eyebrow(text: "Ties into")
                            Text(note).foregroundStyle(style.ink)
                        }
                    }
                    Directions(lines: q.directions)
                    if q.differ { SourcesDiffer() }
                    if progress.done.contains(q.id) {
                        PackButton(title: "Not done after all", icon: "arrow.uturn.backward") { model.undoDone(q.id, pack: pack) }
                    } else {
                        PackButton(title: "Mark done", icon: "checkmark", filled: true) { model.markDone(q.id, pack: pack) }
                    }
                }
                .padding(20)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    private func dayText(_ d: DayRange) -> String {
        switch (d.from, d.to) {
        case let (a?, b?): return "Day \(a) to \(b)"
        case let (a?, nil): return "From Day \(a)"
        case let (nil, b?): return "Until Day \(b)"
        default: return "Any day"
        }
    }
}

struct FactRow: View {
    @Environment(\.packStyle) private var style
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label).font(.footnote.weight(.semibold)).foregroundStyle(style.dim).frame(width: 84, alignment: .leading)
            Text(value).foregroundStyle(style.ink)
            Spacer(minLength: 0)
        }
    }
}

struct Directions: View {
    @Environment(\.packStyle) private var style
    let lines: [String]

    var body: some View {
        if !lines.isEmpty {
            Card {
                Eyebrow(text: "How to get there")
                ForEach(Array(lines.enumerated()), id: \.offset) { i, line in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("\(i + 1)").font(.footnote.weight(.bold)).foregroundStyle(style.accent).frame(width: 18)
                        Text(line).foregroundStyle(style.ink)
                    }
                }
            }
        }
    }
}

struct SourcesDiffer: View {
    @Environment(\.packStyle) private var style
    var body: some View {
        Label("Guides disagree on a detail here. Flag it if the game shows something else.", systemImage: "questionmark.circle")
            .font(.footnote).foregroundStyle(style.dim)
    }
}
