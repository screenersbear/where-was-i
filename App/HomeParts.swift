import SwiftUI

/// Opening hours, with whether it's open at the time he gave. Open or closed shows in the words and
/// the mark as well as the colour.
struct HoursLine: View {
    @Environment(\.packStyle) private var style
    let hours: Hours
    let time: String?

    var body: some View {
        let open = Engine.inWindow(time, hours)
        Label(time == nil ? "Open \(hours.text)" : (open ? "Open now, until \(hours.to)" : "Opens at \(hours.from)"),
              systemImage: open ? "clock" : "clock.badge.xmark")
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(open ? style.accent : style.accent2)
    }
}

/// One side quest in a list, as a line in a guide's quest table: a coloured kind mark, the title and
/// where, a MISSABLE tag when it can close for good, and its difficulty as small diamonds.
struct QuestRow: View {
    @Environment(\.packStyle) private var style
    let quest: Quest
    var time: String?
    var note: String?
    var started = false
    let open: () -> Void

    var body: some View {
        Button { Feedback.tap(); open() } label: {
            HStack(alignment: .center, spacing: 12) {
                Rectangle().fill(quest.kind == "canvas" ? style.accent2 : style.accent).frame(width: 3, height: 34)
                VStack(alignment: .leading, spacing: 3) {
                    Text(quest.title).font(style.title(17)).foregroundStyle(style.ink)
                        .multilineTextAlignment(.leading)
                    Text(note ?? quest.place ?? "").font(.footnote).foregroundStyle(style.dim).lineLimit(2)
                        .multilineTextAlignment(.leading)
                    if started {
                        Text("STARTED").font(.system(size: 9, weight: .bold)).tracking(1.2)
                            .foregroundStyle(style.ground)
                            .padding(.horizontal, 5).padding(.vertical, 2)
                            .background(style.accent, in: GuideShape(radius: 2))
                    }
                    if quest.missable {
                        Text("MISSABLE").font(.system(size: 9, weight: .bold)).tracking(1.2)
                            .foregroundStyle(style.accent2)
                            .padding(.horizontal, 5).padding(.vertical, 2)
                            .overlay(GuideShape(radius: 2).strokeBorder(style.accent2, lineWidth: 1))
                    }
                }
                Spacer(minLength: 8)
                Text(String(repeating: "◆", count: max(1, min(quest.stars, 3))))
                    .font(.system(size: 9)).tracking(1).foregroundStyle(style.accent)
                    .accessibilityLabel("\(max(1, min(quest.stars, 3))) of 3 stars")
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .light)).foregroundStyle(style.dim)
            }
            .padding(.vertical, 10)
            .frame(minHeight: 52)
            .ruled(style.ink)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityIdentifier("quest-\(quest.id)")
    }
}

/// "Still the same?" for the stats that matter, answered with one tap.
struct StatsCheck: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    let loaded: LoadedPack

    var body: some View {
        let p = model.progress(loaded.id)
        let stale = p.statsCheckedAt.map { Date().timeIntervalSince($0) > 6 * 3600 } ?? true
        let filled = loaded.pack.stats.filter { p.stats[$0.id] != nil }
        if stale && !filled.isEmpty {
            Card {
                Eyebrow(text: "Still the same?")
                ForEach(filled) { stat in
                    HStack(alignment: .firstTextBaseline) {
                        Text(stat.label.uppercased()).font(.system(size: 11, weight: .semibold)).tracking(1)
                            .foregroundStyle(style.dim)
                        Spacer()
                        Text(p.stats[stat.id] ?? "").font(style.title(20)).monospacedDigit().foregroundStyle(style.ink)
                    }
                    .ruled(style.ink)
                }
                HStack(spacing: 10) {
                    PackButton(title: "Yes", icon: "checkmark", filled: true) {
                        model.update(loaded.id) { $0.statsCheckedAt = Date() }
                    }
                    PackButton(title: "Update", icon: "pencil") { openStats() }
                }
            }
        }
    }

    @Environment(\.openRoute) private var openRoute
    private func openStats() { openRoute(.stats) }
}

/// Every quest he has marked as started, across the whole game, so he can see what's in progress.
struct StartedQuests: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    let loaded: LoadedPack
    var limit = 99
    let open: (Quest) -> Void

    var body: some View {
        let quests = model.startedQuests(loaded.pack)
        if !quests.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Eyebrow(text: "Started (\(quests.count))")
                ForEach(quests.prefix(limit)) { q in
                    QuestRow(quest: q, note: [loaded.pack.area(q.area)?.name, q.place].compactMap { $0 }.joined(separator: " · "),
                             started: true) { open(q) }
                }
            }
            .accessibilityIdentifier("started-quests")
        }
    }
}
