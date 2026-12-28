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
                        Image(uiImage: image).resizable().scaledToFit().clipShape(GuideShape())
                    }
                    Card {
                        FactRow(label: "Where", value: [pack.area(step.area)?.name, step.place].compactMap { $0 }.joined(separator: " · "))
                        if let hours = step.hours { HoursLine(hours: hours, time: progress.time) }
                        if let day = step.fromDay { FactRow(label: "From", value: "Day \(day)") }
                        if !step.meet.isEmpty { FactRow(label: "You'll meet", value: step.meet.joined(separator: ", ")) }
                        if let boss = step.boss { FactRow(label: "Fight", value: boss) }
                    }
                    ShowOnMapButton(loaded: loaded, id: step.id)
                    if let warning = step.warning, !progress.done.contains(step.id) { PointOfNoReturn(text: warning) }
                    if let g = pack.bossGuide(forStep: step.id), Engine(pack: pack).shows(g, progress) {
                        PackButton(title: "How to beat \(g.title)", icon: "shield") { path.append(.guide(g.id)) }
                            .accessibilityIdentifier("boss-guide")
                    }
                    Directions(lines: step.directions)
                    PageAsk(loaded: loaded, id: step.id)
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
                    Eyebrow(text: q.category ?? (q.kind == "canvas" ? "Canvas of Prayers" : "Side quest"))
                    Text(q.title).font(style.title(30)).foregroundStyle(style.ink)
                    if let reason = engine.lockReason(q, progress) {
                        Label("Not yet: \(engine.describe(reason))", systemImage: "lock").foregroundStyle(style.accent2)
                    }
                    if q.missable, let why = q.missableReason {
                        Label("Missable. \(why)", systemImage: "exclamationmark.circle").foregroundStyle(style.accent2)
                            .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("missable-reason")
                    } else if q.chapterOnly == true {
                        Label(pack.has("replay") ? "Tied to one chapter. Replay it with Chapter Select." : "Tied to one \(pack.storyUnit).", systemImage: "exclamationmark.circle")
                            .foregroundStyle(style.accent2)
                    } else if q.missable {
                        Label("Missable: it can close for good.", systemImage: "exclamationmark.circle").foregroundStyle(style.accent2)
                    }
                    Card {
                        FactRow(label: "Where", value: [pack.area(q.area)?.name, q.place].compactMap { $0 }.joined(separator: " · "))
                        if let giver = q.giver { FactRow(label: "From", value: giver) }
                        if let hours = q.hours {
                            GiverHours(giver: q.giver, hours: hours, time: progress.time, oneSource: q.hoursSources == 1)
                        }
                        if let days = q.days, days.from != nil || days.to != nil {
                            FactRow(label: "Days", value: dayText(days))
                        }
                        if let text = q.requiresText, !text.isEmpty { FactRow(label: "Opens", value: text) }
                        FactRow(label: "Difficulty", value: ["Easy", "Medium", "Hard"][max(0, min(q.stars, 3) - 1)])
                        if let fight = q.fight, let enemy = fight.enemy {
                            FactRow(label: "Fight", value: [enemy, fight.note].compactMap { $0 }.joined(separator: ". "))
                        }
                        if let reward = q.reward { FactRow(label: "Reward", value: reward) }
                        if let hard = q.hard { FactRow(label: "On Hard", value: hard) }
                        if pack.chapters != nil { FactRow(label: pack.story == nil ? "Chapter" : "When", value: Engine(pack: pack).replayHint(q)) }
                        if let count = q.count { CountRow(loaded: loaded, quest: q, total: count) }
                    }
                    ShowOnMapButton(loaded: loaded, id: q.id)
                    QuestHints(loaded: loaded, questID: q.id)
                    if let places = q.places, !places.isEmpty {
                        Card {
                            Eyebrow(text: "Where they are")
                            ForEach(places, id: \.self) { Text($0).foregroundStyle(style.ink) }
                        }
                    }
                    if let note = q.chainNote ?? q.chain.map({ "Part of \($0)." }) {
                        Card {
                            Eyebrow(text: "Ties into")
                            Text(note).foregroundStyle(style.ink)
                        }
                    }
                    if let g = pack.bossGuide(forQuest: q.id) {
                        BossGuideLink(guide: g)
                    }
                    if let steps = q.questSteps, !steps.isEmpty {
                        QuestSteps(steps: steps, time: progress.time)
                    } else {
                        Directions(lines: q.directions)
                    }
                    PageAsk(loaded: loaded, id: q.id)
                    if q.differ { SourcesDiffer() }
                    if q.count != nil {
                        EmptyView()
                    } else if progress.done.contains(q.id) {
                        PackButton(title: "Not done after all", icon: "arrow.uturn.backward") { model.undoDone(q.id, pack: pack) }
                    } else {
                        if progress.active.contains(q.id) {
                            Label("Started. It's in your started list.", systemImage: "flag.fill")
                                .font(.callout.weight(.semibold)).foregroundStyle(style.accent)
                            PackButton(title: "Not started after all", icon: "arrow.uturn.backward") {
                                model.setStarted(q.id, false, pack: pack)
                            }
                            .accessibilityIdentifier("unstart-quest")
                        } else {
                            PackButton(title: "I've started it", icon: "flag") { model.setStarted(q.id, true, pack: pack) }
                                .accessibilityIdentifier("start-quest")
                        }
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

/// "3 of 6" with minus and plus, for groups like towers.
struct CountRow: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    let loaded: LoadedPack
    let quest: Quest
    let total: Int

    var body: some View {
        let have = model.progress(loaded.id).counts?[quest.id]
            ?? (model.progress(loaded.id).done.contains(quest.id) ? total : 0)
        HStack(spacing: 12) {
            Text("Done").font(.footnote.weight(.semibold)).foregroundStyle(style.dim).frame(width: 84, alignment: .leading)
            Button { Feedback.tap(); model.setCount(quest.id, to: max(0, have - 1), pack: loaded.pack) } label: {
                Image(systemName: "minus").frame(width: 44, height: 44)
            }
            .accessibilityLabel("One fewer")
            Text("\(min(have, total)) of \(total)").font(.body.monospacedDigit()).foregroundStyle(style.ink)
            Button { Feedback.tap(); model.setCount(quest.id, to: min(total, have + 1), pack: loaded.pack) } label: {
                Image(systemName: "plus").frame(width: 44, height: 44)
            }
            .accessibilityLabel("One more")
            Spacer(minLength: 0)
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
        Label("Guides disagree on a detail here. Tell Claude if the game shows something else.", systemImage: "questionmark.circle")
            .font(.footnote).foregroundStyle(style.dim)
    }
}
