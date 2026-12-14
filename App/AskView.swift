import SwiftUI

/// Ask by typing or speaking. The guide finds the passages that fit (how the game works, quests, their steps,
/// the story) and the phone's own model answers from them in a sentence or two, with the guide's words under it.
/// A quest or story step shows its buttons only when that page is the answer. The answer stays until he asks again.
struct AskView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    @StateObject private var speech = SpeechInput()
    let loaded: LoadedPack
    @Binding var path: [Route]
    @State private var question = ""
    @State private var answer: String?
    @State private var top: Search.Hit?
    @State private var page: String?
    @State private var notes: [Search.Hit] = []
    @State private var worded: String?
    @State private var wording = false
    @State private var asked = ""
    @State private var next: String?
    @FocusState private var typing: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Ask").font(style.title(30)).foregroundStyle(style.ink)
                HStack(spacing: 8) {
                    // The clear button sits inside the field's right end; its space stays when empty so text never shifts.
                    ZStack(alignment: .trailing) {
                        TextField("Where do I go next?", text: $question, axis: .vertical)
                            .focused($typing)
                            .submitLabel(.search)
                            .onSubmit(ask)
                            .padding(.leading, 12).padding(.vertical, 12).padding(.trailing, 44)
                            .frame(minHeight: 48)
                            .foregroundStyle(style.ink)
                            .accessibilityIdentifier("ask-field")
                        Button { Feedback.tap(); question = ""; typing = true } label: {
                            Image(systemName: "xmark.circle.fill").font(.title3).foregroundStyle(style.dim)
                                .frame(width: 44, height: 48)
                        }
                        .opacity(question.isEmpty ? 0 : 1)
                        .disabled(question.isEmpty)
                        .accessibilityLabel("Clear the question")
                        .accessibilityIdentifier("ask-clear")
                    }
                    .background(style.panel, in: GuideShape())
                    Button { Feedback.tap(); toggleVoice() } label: {
                        Image(systemName: speech.listening ? "stop.circle.fill" : "mic")
                            .font(.title3.weight(.light)).frame(width: 48, height: 48)
                            .background(speech.listening ? style.accent.opacity(0.25) : style.panel, in: GuideShape())
                    }
                    .accessibilityLabel(speech.listening ? "Stop listening" : "Ask out loud")
                }
                if let problem = speech.problem { Text(problem).font(.footnote).foregroundStyle(style.accent2) }
                PackButton(title: "Ask", icon: "magnifyingglass", filled: true, action: ask)
                if let answer {
                    Card {
                        if let worded {
                            Text(worded).foregroundStyle(style.ink).fixedSize(horizontal: false, vertical: true)
                                .textSelection(.enabled).accessibilityIdentifier("answer-worded")
                            Eyebrow(text: "From the guide")
                        } else if wording {
                            Label("Putting it in a sentence...", systemImage: "text.bubble")
                                .font(.footnote).foregroundStyle(style.dim)
                        }
                        Text(answer).foregroundStyle(worded == nil ? style.ink : style.dim)
                            .fixedSize(horizontal: false, vertical: true)
                            .textSelection(.enabled).accessibilityIdentifier("answer")
                        if let top {
                            PackButton(title: "I'm on this", icon: "location") { placeHere(top) }
                                .accessibilityIdentifier("ask-place")
                            PackButton(title: "Open its page", icon: "book") { openHit(top) }
                            PackButton(title: "Done, what's next", icon: "checkmark") { doneThenNext(top) }
                        }
                        if let page, let g = loaded.pack.guide(page) {
                            PackButton(title: "Open \(g.title)", icon: "book") { path.append(.guide(page)) }
                                .accessibilityIdentifier("ask-open-guide")
                        }
                    }
                    if let next {
                        Card {
                            Eyebrow(text: "Next")
                            Text(next).foregroundStyle(style.ink).accessibilityIdentifier("ask-next")
                        }
                    }
                }
            }
            .padding(20)
        }
        .navigationTitle("Ask")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: speech.transcript) { _, text in if !text.isEmpty { question = text } }
        // A text field that grows to more lines takes Return as a new line, so Return asks instead.
        .onChange(of: question) { _, text in
            if text.contains("\n") { question = text.replacingOccurrences(of: "\n", with: ""); ask() }
        }
        .onChange(of: speech.listening) { _, listening in if !listening && !question.isEmpty { ask() } }
    }

    private func toggleVoice() {
        if speech.listening { speech.stop() } else { typing = false; speech.start() }
    }

    private func ask() {
        let q = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        Feedback.tap()
        typing = false
        let pack = loaded.pack
        let progress = model.progress(pack.id)
        let found = Guide.answer(q, in: pack, difficulty: progress.difficulty,
                                 hidden: Engine(pack: pack).hiddenGuides(progress))
        asked = q
        next = nil
        worded = nil
        top = found?.link
        page = found?.page
        notes = found?.notes ?? []
        answer = found?.text ?? "I couldn't find that in this guide. Try other words, or tell Claude it's missing."
        // The phone's own model writes a short answer from the passages the guide found; the guide's words stay under it.
        guard found != nil, OnDeviceAI.available else { return }
        wording = true
        Task {
            let text = await OnDeviceAI.answer(question: q, notes: notes, pack: pack)
            wording = false
            if asked == q { worded = text }
        }
    }

    /// A quest or story step he typed is where he is now: everything the guide puts before it counts as done.
    private func placeHere(_ hit: Search.Hit) {
        model.place(hit.id, finished: false, pack: loaded.pack)
        let up = Engine(pack: loaded.pack).nextUp(model.progress(loaded.id)).first
        next = "Got it, you're on \(hit.title)." + (up.map { " The story's next step is \($0.title)." } ?? "")
    }

    private func openHit(_ hit: Search.Hit) {
        switch hit.kind {
        case .step: path.append(.step(hit.id))
        case .quest: path.append(.quest(hit.id))
        case .fact, .guide: break
        }
    }

    private func doneThenNext(_ hit: Search.Hit) {
        model.markDone(hit.id, pack: loaded.pack)
        let up = Engine(pack: loaded.pack).nextUp(model.progress(loaded.id)).first
        next = up.map { "Marked \(hit.title) done. Next up: \($0.title), in \(loaded.pack.area($0.area)?.name ?? $0.area)." }
            ?? "Marked \(hit.title) done."
    }
}
