import SwiftUI

/// One don't-miss hint: its kind, the clue, and, once tapped open, how to do it and when it closes.
struct HintRow: View {
    @Environment(\.packStyle) private var style
    let hint: Hint
    let closes: String?
    var gone = false
    @State private var open = false

    var body: some View {
        Button {
            Feedback.tap()
            withAnimation(Motion.calm) { open.toggle() }
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: icon).font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(gone ? style.dim : tone).frame(width: 22, height: 22).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text((gone ? "Gone · " : "") + hint.label).font(.caption.weight(.bold)).foregroundStyle(gone ? style.dim : tone)
                    Text(hint.clue).font(.callout).foregroundStyle(gone ? style.dim : style.ink)
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    if open {
                        ForEach(Array((hint.how ?? []).enumerated()), id: \.offset) { _, line in
                            Text("· " + line).font(.footnote).foregroundStyle(style.ink)
                                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        }
                        if let closes {
                            Text(closes).font(.footnote.weight(.semibold)).foregroundStyle(tone)
                        }
                        if hint.sources == 1 {
                            Text("Only one guide gives this.").font(.caption).foregroundStyle(style.dim)
                        }
                    }
                }
                Spacer(minLength: 4)
                Image(systemName: open ? "chevron.up" : "chevron.down").font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(style.dim).accessibilityHidden(true)
            }
            .padding(.vertical, 8)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityIdentifier("hint-\(hint.id)")
        .accessibilityValue(open ? "Open" : "Closed")
    }

    private var icon: String {
        switch hint.kind {
        case "hidden-fight": return "eye"
        case "missable": return "exclamationmark.triangle"
        case "locked-after": return "lock"
        default: return "arrow.uturn.backward"
        }
    }

    /// Warm for what can be lost, the look's accent for the rest. Both read on every look's ground.
    private var tone: Color {
        switch hint.kind {
        case "missable", "locked-after":
            return style.scheme == .dark ? Color(hex: "#F0B44C") : Color(hex: "#8A5200")
        default:
            return style.lookKind == .plain ? style.accent : LookText.headInk(style)
        }
    }
}

/// "Don't miss" on a game's home: the hints for the region on screen, up to three, and a way to see them all.
/// Folded (the game menus), it's one line, "Don't miss here: 3", that opens on a tap, so the quest list
/// stays where it is.
struct DontMissCard: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    let loaded: LoadedPack
    let area: String?
    var folded = false
    let all: () -> Void
    @State private var open = false

    var body: some View {
        let progress = model.progress(loaded.id)
        let engine = Engine(pack: loaded.pack)
        let here = engine.hints(progress, area: area)
        let total = engine.hints(progress).count
        if !here.isEmpty {
            Card {
                if folded { toggle(here.count) }
                if !folded || open {
                    if !folded {
                        Eyebrow(text: area.flatMap { loaded.pack.area($0)?.name }.map { "Don't miss in \($0)" } ?? "Don't miss")
                    }
                    ForEach(here.prefix(3)) { h in HintRow(hint: h, closes: engine.closes(h, progress)) }
                    PackButton(title: total > 3 ? "All \(total) hints" : "All hints", icon: "list.bullet") { Feedback.tap(); all() }
                        .accessibilityIdentifier("all-hints")
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("dont-miss")
        }
    }

    /// The folded card's one line: how many hints there are here, and a chevron that turns when it opens.
    private func toggle(_ count: Int) -> some View {
        Button {
            Feedback.tap()
            withAnimation(Motion.calm) { open.toggle() }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "exclamationmark.triangle").font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(LookText.headInk(style)).frame(width: 22).accessibilityHidden(true)
                Text("Don't miss here: \(count)").font(.callout.weight(.semibold)).foregroundStyle(style.ink)
                Spacer(minLength: 4)
                Image(systemName: open ? "chevron.up" : "chevron.down").font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(style.dim).accessibilityHidden(true)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityIdentifier("dont-miss-toggle")
        .accessibilityValue(open ? "Open" : "Closed")
        .accessibilityHint(open ? "Hide the hints" : "Show the hints")
    }
}

/// Every don't-miss hint he has reached, by region. What he can no longer do shows last, so he knows.
struct HintsView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    let loaded: LoadedPack

    var body: some View {
        let pack = loaded.pack
        let progress = model.progress(pack.id)
        let engine = Engine(pack: pack)
        let shown = engine.hints(progress, all: true).filter { engine.state($0, progress) != .done }
        let hidden = (pack.hints ?? []).filter { !engine.shows($0, progress) }.count
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Text("Don't miss").font(style.title(30)).foregroundStyle(style.ink)
                Text("Hidden fights and how to open them, things that can be missed for good, and places worth coming back to.")
                    .font(.callout).foregroundStyle(style.dim)
                ForEach(groups(shown, pack), id: \.title) { group in
                    VStack(alignment: .leading, spacing: 0) {
                        Eyebrow(text: "\(group.title) (\(group.hints.count))").padding(.bottom, 4)
                        ForEach(group.hints) { h in
                            HintRow(hint: h, closes: engine.closes(h, progress), gone: engine.state(h, progress) == .gone)
                        }
                    }
                }
                if hidden > 0 {
                    Text(hidden == 1 ? "1 more hint further on, kept hidden until you get there."
                         : "\(hidden) more hints further on, kept hidden until you get there.")
                        .font(.footnote).foregroundStyle(style.dim)
                }
            }
            .padding(20)
        }
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("hints-page")
    }

    private struct HintGroup { let title: String; let hints: [Hint] }

    private func groups(_ hints: [Hint], _ pack: Pack) -> [HintGroup] {
        let engine = Engine(pack: pack)
        let progress = model.progress(pack.id)
        let live = hints.filter { engine.state($0, progress) != .gone }
        var out = pack.areas.compactMap { a -> HintGroup? in
            let here = live.filter { $0.area == a.id }
            return here.isEmpty ? nil : HintGroup(title: a.name, hints: here)
        }
        let anywhere = live.filter { $0.area == nil || pack.area($0.area ?? "") == nil }
        if !anywhere.isEmpty { out.append(HintGroup(title: "Anywhere", hints: anywhere)) }
        let gone = hints.filter { engine.state($0, progress) == .gone }
        if !gone.isEmpty { out.append(HintGroup(title: "Too late this run", hints: gone)) }
        return out
    }
}

/// Hints about one quest, on its full page.
struct QuestHints: View {
    @EnvironmentObject var model: AppModel
    let loaded: LoadedPack
    let questID: String

    var body: some View {
        let progress = model.progress(loaded.id)
        let engine = Engine(pack: loaded.pack)
        let hints = loaded.pack.hints(forQuest: questID).filter { engine.shows($0, progress) }
        if !hints.isEmpty {
            Card {
                Eyebrow(text: "Don't miss")
                ForEach(hints) { h in
                    HintRow(hint: h, closes: engine.closes(h, progress), gone: engine.state(h, progress) == .gone)
                }
            }
        }
    }
}
