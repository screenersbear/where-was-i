import SwiftUI

/// Ask by typing or speaking. The answer comes from the pack, worded by Apple's on-device model when the
/// phone has it, and always checked for spoilers. Follow-up buttons take the next step.
struct AskView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    @StateObject private var speech = SpeechInput()
    let loaded: LoadedPack
    @Binding var path: [Route]
    @State private var question = ""
    @State private var answer: String?
    @State private var top: Search.Hit?
    @State private var thinking = false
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
                        .background(style.panel, in: RoundedRectangle(cornerRadius: 12))
                        .foregroundStyle(style.ink)
                        .accessibilityIdentifier("ask-field")
                    Button { Feedback.tap(); toggleVoice() } label: {
                        Image(systemName: speech.listening ? "stop.circle.fill" : "mic")
                            .font(.title3.weight(.light)).frame(width: 48, height: 48)
                            .background(speech.listening ? style.accent.opacity(0.25) : style.panel, in: RoundedRectangle(cornerRadius: 12))
                    }
                    .accessibilityLabel(speech.listening ? "Stop listening" : "Ask out loud")
                }
                if let problem = speech.problem { Text(problem).font(.footnote).foregroundStyle(style.accent2) }
                PackButton(title: thinking ? "Looking..." : "Ask", icon: "magnifyingglass", filled: true, action: ask)
                if let answer {
                    Card {
                        Text(answer).foregroundStyle(style.ink).accessibilityIdentifier("answer")
                        if let top, top.kind != .fact {
                            HStack(spacing: 10) {
                                PackButton(title: "Where is that?", icon: "map") { openHit(top) }
                                PackButton(title: "Done, what's next", icon: "checkmark") { doneThenNext(top) }
                            }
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
        guard !q.isEmpty, !thinking else { return }
        typing = false
        let pack = loaded.pack
        let hits = Search.run(q, in: pack)
        top = hits.first
        guard let first = hits.first else {
            answer = "I couldn't find that in this guide. Try other words, or flag it as missing."
            return
        }
        let scripted = Search.scriptedAnswer(first, in: pack)
        answer = scripted
        thinking = true
        Task {
            let worded = await OnDeviceAI.answer(question: q, notes: hits, pack: pack)
            // The model's wording is used only when it trips none of the pack's spoiler words,
            // unless he's replaying a game he has finished.
            let replaying = model.progress(pack.id).isReplay
            if let worded, replaying || !pack.spoilerWords.contains(where: { Engine.containsWord(worded, $0) }) {
                answer = worded
            }
            thinking = false
        }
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
        let next = Engine(pack: loaded.pack).nextUp(model.progress(loaded.id)).first
        answer = next.map { "Marked done. Next up: \($0.title), in \(loaded.pack.area($0.area)?.name ?? $0.area)." }
            ?? "Marked done."
        top = next.map { Search.Hit(kind: .step, id: $0.id, title: $0.title, text: "", score: 1) }
    }
}
