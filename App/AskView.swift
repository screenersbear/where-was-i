import SwiftUI

/// Ask by typing or speaking. The answer comes from the pack and stays on screen until he asks again;
/// Apple's on-device wording only shows under it when he taps. A quest name he typed can place him.
struct AskView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    @StateObject private var speech = SpeechInput()
    let loaded: LoadedPack
    @Binding var path: [Route]
    @State private var question = ""
    @State private var answer: String?
    @State private var top: Search.Hit?
    @State private var asked = ""
    @State private var next: String?
    @FocusState private var typing: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Ask").font(style.title(30)).foregroundStyle(style.ink)
                HStack(spacing: 8) {
                    TextField("Where do I go next?", text: $question, axis: .vertical)
                        .focused($typing)
                        .submitLabel(.search)
                        .onSubmit(ask)
                        .padding(12)
                        .frame(minHeight: 48)
                        .background(style.panel, in: GuideShape())
                        .foregroundStyle(style.ink)
                        .accessibilityIdentifier("ask-field")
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
                        AnswerBlock(text: answer, question: asked, notes: top.map { [$0] } ?? [], pack: loaded.pack)
                        if let top, top.kind != .fact {
                            HStack(spacing: 10) {
                                PackButton(title: "Open its page", icon: "book") { openHit(top) }
                                PackButton(title: "I'm on this", icon: "location") { placeHere(top) }
                                    .accessibilityIdentifier("ask-place")
                            }
                            PackButton(title: "Done, what's next", icon: "checkmark") { doneThenNext(top) }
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
        let hits = Search.run(q, in: pack)
        asked = q
        next = nil
        top = hits.first
        answer = hits.first.map { Search.scriptedAnswer($0, in: pack) }
            ?? "I couldn't find that in this guide. Try other words, or flag it as missing."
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
        case .fact: break
        }
    }

    private func doneThenNext(_ hit: Search.Hit) {
        model.markDone(hit.id, pack: loaded.pack)
        let up = Engine(pack: loaded.pack).nextUp(model.progress(loaded.id)).first
        next = up.map { "Marked \(hit.title) done. Next up: \($0.title), in \(loaded.pack.area($0.area)?.name ?? $0.area)." }
            ?? "Marked \(hit.title) done."
    }
}
