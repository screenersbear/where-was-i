import SwiftUI

/// An answer that stays on screen until he asks something else. The guide's own words come first;
/// Apple's on-device wording shows under them only when he taps for it, and only if it trips no spoiler.
struct AnswerBlock: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    let text: String
    let question: String
    let notes: [Search.Hit]
    let pack: Pack
    var id = "answer"
    @State private var other: String?
    @State private var thinking = false
    @State private var noOther = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(text).foregroundStyle(style.ink).fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled).accessibilityIdentifier(id)
            if let other {
                Eyebrow(text: "Said another way")
                Text(other).foregroundStyle(style.ink).fixedSize(horizontal: false, vertical: true)
            } else if noOther {
                Text("No other wording that stays spoiler-free, so the guide's words above are the answer.")
                    .font(.footnote).foregroundStyle(style.dim)
            } else if OnDeviceAI.available && !notes.isEmpty {
                Button { reword() } label: {
                    Label(thinking ? "Wording it..." : "Say it another way", systemImage: "text.bubble")
                        .font(.footnote.weight(.semibold)).foregroundStyle(style.accent).frame(minHeight: 44)
                }
                .disabled(thinking)
                .accessibilityIdentifier("\(id)-reword")
            }
        }
        .onChange(of: text) { _, _ in other = nil; noOther = false }
    }

    private func reword() {
        Feedback.tap()
        thinking = true
        let askedFor = text
        Task {
            let worded = await OnDeviceAI.answer(question: question, notes: notes, pack: pack)
            defer { thinking = false }
            guard askedFor == text else { return }   // he has asked something else since
            let replaying = model.progress(pack.id).isReplay
            if let worded, replaying || !pack.spoilerWords.contains(where: { Engine.containsWord(worded, $0) }) {
                other = worded
            } else {
                noOther = true
            }
        }
    }
}

/// "Ask about this quest" at the bottom of a quest or story page. Answers come from that page only.
struct PageAsk: View {
    @Environment(\.packStyle) private var style
    let loaded: LoadedPack
    let id: String
    @State private var question = ""
    @State private var asked = ""
    @State private var answer: String?
    @FocusState private var typing: Bool

    var body: some View {
        Card {
            Eyebrow(text: loaded.pack.quest(id) != nil ? "Ask about this quest" : "Ask about this step")
            HStack(spacing: 8) {
                TextField("Where, when, who, how to beat it...", text: $question)
                    .focused($typing).submitLabel(.search).onSubmit(ask)
                    .padding(12).frame(minHeight: 48)
                    .background(style.ground.opacity(0.5), in: GuideShape())
                    .foregroundStyle(style.ink)
                    .accessibilityIdentifier("page-ask-field")
                Button(action: ask) {
                    Image(systemName: "arrow.right").font(.body.weight(.semibold)).frame(width: 48, height: 48)
                        .foregroundStyle(style.ground).background(style.accent, in: GuideShape())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Ask")
                .accessibilityIdentifier("page-ask")
            }
            if let answer {
                AnswerBlock(text: answer, question: asked, notes: [note], pack: loaded.pack, id: "page-answer")
            }
        }
    }

    private var note: Search.Hit {
        let pack = loaded.pack
        let all = Search.answer("who where when reward unlock fight how", about: id, in: pack)
        return Search.Hit(kind: pack.quest(id) != nil ? .quest : .step, id: id, title: pack.title(of: id), text: all, score: 1)
    }

    private func ask() {
        let q = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        Feedback.tap()
        typing = false
        asked = q
        answer = Search.answer(q, about: id, in: loaded.pack)
    }
}
