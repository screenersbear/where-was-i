import SwiftUI

/// Where he is in the story, set in one tap: the chapters in order, the one he's in marked.
/// First run: a later chapter moves him there; an earlier one means replaying it, so it offers a replay
/// that keeps his first-run place. Replay: pick the chapter he loaded with Chapter Select, or after the credits.
/// On a first run, chapters still ahead show only their number, never their title.
struct ChapterSwitch: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    @Environment(\.dismiss) private var dismiss
    let loaded: LoadedPack
    /// First run: an earlier chapter he tapped, waiting on "Replay Chapter N".
    @State private var goingBack: Int?

    private var pack: Pack { loaded.pack }

    var body: some View {
        let progress = model.progress(pack.id)
        let now = Engine(pack: pack).currentChapter(progress)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    summary(progress, now)
                    if let back = goingBack, !progress.isReplay { goBackCard(back, now: now) }
                    if let now, !Engine(pack: pack).chapterSteps(now).isEmpty { partsCard(now, progress) }
                    Card {
                        Eyebrow(text: progress.isReplay ? "Which chapter have you loaded?" : pack.story?.ask ?? "Which chapter are you in?")
                        if progress.isReplay {
                            row(id: "after-credits", label: "After the credits", title: "Every region open", on: now == nil) {
                                model.setReplayChapter(nil, pack: pack)
                                dismiss()
                            }
                        }
                        ForEach(pack.chapters ?? []) { c in
                            let ahead = !progress.isReplay && (now ?? 0) < c.number
                            row(id: "chapter-row-\(c.number)", label: pack.chapterName(c.number),
                                title: ahead ? c.cue : (pack.chapterTitle(c.number) ?? c.cue), on: now == c.number) { pick(c.number, progress, now) }
                        }
                    }
                    if progress.isReplay {
                        PackButton(title: "Back to my first playthrough", icon: "arrow.uturn.backward") {
                            model.setReplay(false, pack: pack)
                            dismiss()
                        }
                        .accessibilityIdentifier("back-to-first-run")
                    }
                }
                .padding(20)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("chapter-switch")
            }
            .background { ZStack { style.ground; LookBackdrop() }.ignoresSafeArea().accessibilityHidden(true) }
            .navigationTitle(pack.storyUnit.capitalized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { Feedback.tap(); dismiss() }.frame(minHeight: 44)
                        .accessibilityIdentifier("chapter-switch-done")
                }
            }
        }
    }

    /// Where he is now and what that means for side quests: open, closing soon, opening later.
    private func summary(_ progress: GameProgress, _ now: Int?) -> some View {
        let counts = Engine(pack: pack).timingCounts(progress, area: nil)
        let place = now.map { pack.chapterHeading($0) } ?? "After the credits"
        let part = Engine(pack: pack).partLabel(progress)
        var parts = ["\(counts.open) open"]
        if counts.closing > 0 { parts.append("\(counts.closing) closing soon") }
        if counts.later > 0 { parts.append("\(counts.later) open later") }
        return Card {
            Eyebrow(text: progress.isReplay ? "Replaying" : "You're in")
            Text(place).font(style.title(22)).foregroundStyle(ink).fixedSize(horizontal: false, vertical: true)
            if let part { Text(part).font(.callout.weight(.semibold)).foregroundStyle(ink) }
            Text("Side quests and extras: " + parts.joined(separator: " · "))
                .font(.callout).foregroundStyle(dim).fixedSize(horizontal: false, vertical: true)
        }
    }

    /// The main story parts of the chapter he's in, the one he's on marked. Side quests open and close with
    /// these parts, so setting it here is what makes "open now" right. On a first run, parts still ahead
    /// show only their number; a replay shows every title, since he knows the story.
    private func partsCard(_ n: Int, _ progress: GameProgress) -> some View {
        let engine = Engine(pack: pack)
        let parts = engine.chapterSteps(n)
        let on = engine.storyStep(progress)
        let onIndex = parts.firstIndex { $0.id == on?.id } ?? -1
        return Card {
            Eyebrow(text: pack.story == nil ? "Which part of \(pack.chapterName(n)) are you on?" : "How far through this \(pack.storyUnit) are you?")
            Text("Side quests open as the main story moves on, so this keeps what's open right.")
                .font(.footnote).foregroundStyle(dim).fixedSize(horizontal: false, vertical: true)
            ForEach(Array(parts.enumerated()), id: \.element.id) { i, step in
                let ahead = !progress.isReplay && i > onIndex
                row(id: "part-row-\(i + 1)", label: "Part \(i + 1)", title: ahead ? nil : step.title, on: step.id == on?.id) {
                    if step.id != on?.id { model.setPart(step.id, pack: pack) }
                    dismiss()
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("chapter-parts")
    }

    /// Going back on a first run means replaying: his place is kept and he can switch back any time.
    private func goBackCard(_ n: Int, now: Int?) -> some View {
        Card {
            Eyebrow(text: "Going back")
            if pack.has("replay") {
                Text("Going back to \(pack.chapterName(n)) means replaying it with Chapter Select. Your place in "
                     + (now.map { pack.chapterName($0) } ?? "the story") + " is kept, and you can switch back any time.")
                    .foregroundStyle(ink).fixedSize(horizontal: false, vertical: true)
                PackButton(title: "Replay \(pack.chapterName(n))", icon: "arrow.counterclockwise", filled: true) {
                    model.setReplayChapter(n, pack: pack)
                    dismiss()
                }
                .accessibilityIdentifier("replay-chapter-\(n)")
            } else {
                Text((pack.story == nil ? "This game has no chapter select, so the" : "The") + " guide follows your save. If you set your place too far on, use Find my spot.")
                    .foregroundStyle(ink).fixedSize(horizontal: false, vertical: true)
            }
            PackButton(title: "Stay where I am", icon: "xmark") { withAnimation(Motion.calm) { goingBack = nil } }
                .accessibilityIdentifier("stay-in-chapter")
        }
    }

    private func pick(_ n: Int, _ progress: GameProgress, _ now: Int?) {
        if progress.isReplay {
            model.setReplayChapter(n, pack: pack)
            dismiss()
        } else if let now, n < now {
            withAnimation(Motion.calm) { goingBack = n }
        } else if n == now {
            goingBack = nil
            dismiss()
        } else if let first = pack.steps.filter({ $0.chapter == n }).min(by: { $0.order < $1.order }) {
            model.place(first.id, finished: false, pack: pack)
            dismiss()
        }
    }

    private func row(id: String, label: String, title: String?, on: Bool, _ action: @escaping () -> Void) -> some View {
        Button { Feedback.tap(); action() } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(style.capsTitles ? label.uppercased() : label).font(rowFont).foregroundStyle(ink)
                    if let title {
                        Text(title).font(.footnote).foregroundStyle(dim).multilineTextAlignment(.leading)
                    }
                }
                Spacer(minLength: 8)
                if on {
                    Text("You're here").font(.caption.weight(.bold)).foregroundStyle(hereInk)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(hereGround, in: Capsule())
                }
                Image(systemName: on ? "checkmark" : "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(dim)
                    .frame(width: 16)
            }
            .padding(.horizontal, 10).padding(.vertical, 6)
            .frame(minHeight: 48)
            .background(LookRowBackground(state: on ? .started : .open))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityIdentifier(id)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private var rowFont: Font {
        switch style.lookKind {
        case .lr: return LR.wide(13, .semibold)
        case .rebirth: return RB.font(15)
        case .rdr2: return RD.cond(18)
        case .plain: return .body.weight(.semibold)
        }
    }

    /// Words on the game's panels: dark on Rebirth's white cards, light on the dark ones.
    private var ink: Color {
        switch style.lookKind {
        case .lr: return LR.row
        case .rebirth: return RB.ink
        case .rdr2: return RD.white
        case .plain: return style.ink
        }
    }

    private var dim: Color {
        switch style.lookKind {
        case .lr: return LR.dim
        case .rebirth: return RB.dim
        case .rdr2: return RD.dim
        case .plain: return style.dim
        }
    }

    private var hereInk: Color { style.lookKind == .rebirth ? .white : (style.lookKind == .plain ? style.ground : .black) }
    private var hereGround: Color {
        switch style.lookKind {
        case .lr: return LR.teal
        case .rebirth: return RB.blue
        case .rdr2: return Color(hex: "#CCA56A")
        case .plain: return style.accent
        }
    }
}

/// Opens the chapter switch from the chapter shown at the top of a game's menu, with a chevron so it reads as tappable.
struct ChapterSwitchOpener: ViewModifier {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    let loaded: LoadedPack
    let tint: Color
    let id: String
    @State private var showing = false

    func body(content: Content) -> some View {
        Button { Feedback.tap(); showing = true } label: {
            HStack(spacing: 6) {
                content
                Image(systemName: "chevron.down").font(.system(size: 12, weight: .bold)).foregroundStyle(tint)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityHint("Change the \(loaded.pack.storyUnit) you're in")
        .accessibilityIdentifier(id)
        .sheet(isPresented: $showing) {
            ChapterSwitch(loaded: loaded)
                .environment(\.packStyle, style)
                .environmentObject(model)
                .presentationDetents([.large])
                .preferredColorScheme(style.scheme)
        }
    }
}

extension View {
    func opensChapterSwitch(_ loaded: LoadedPack, tint: Color, id: String = "open-chapter-switch") -> some View {
        modifier(ChapterSwitchOpener(loaded: loaded, tint: tint, id: id))
    }
}

/// "Change chapter" on the replay home page.
struct ChapterSwitchLink: View {
    @Environment(\.packStyle) private var style
    let loaded: LoadedPack

    var body: some View {
        Text("Change \(loaded.pack.storyUnit)").font(.callout.weight(.semibold)).foregroundStyle(style.lookKind == .plain ? style.accent : LookText.headInk(style))
            .opensChapterSwitch(loaded, tint: style.lookKind == .plain ? style.accent : LookText.headInk(style), id: "replay-chapter-switch")
    }
}
