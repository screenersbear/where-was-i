import SwiftUI

/// "Find my spot": a few taps (day, which areas are started or done, the last scene he remembers),
/// then the app says where he is.
struct FindSpotView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    let loaded: LoadedPack
    @Binding var path: [Route]
    @State private var day = 1
    @State private var time: String?
    @State private var answers: [String: ChainAnswer] = [:]

    private var pack: Pack { loaded.pack }
    private var maxDay: Int { pack.clock?.extraDay ?? pack.clock?.maxDays ?? 30 }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Find my spot").font(style.title(30)).foregroundStyle(style.ink)
                if pack.has("clock") { dayCard }
                ForEach(pack.chains.filter { ($0.fromDay ?? 0) <= day }) { chain in chainCard(chain) }
                PackButton(title: "Show me where I am", icon: "location", filled: true) { finish() }
                    .accessibilityIdentifier("show-me")
            }
            .padding(20)
        }
        .navigationTitle("Find my spot")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: loadPrevious)
    }

    private var dayCard: some View {
        Card {
            Eyebrow(text: "What day is it in the game?")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 7), spacing: 8) {
                ForEach(1...maxDay, id: \.self) { d in
                    Button { Feedback.tap(); day = d } label: {
                        Text("\(d)").font(.callout.weight(.medium)).frame(maxWidth: .infinity, minHeight: 44)
                            .foregroundStyle(d == day ? style.ground : style.ink)
                            .background(d == day ? style.accent : style.ground.opacity(0.4), in: RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityIdentifier("day-\(d)")
                }
            }
            Menu {
                Button("I don't know") { Feedback.tap(); time = nil }
                ForEach(0..<24, id: \.self) { h in
                    let t = String(format: "%02d:00", h)
                    Button(t) { Feedback.tap(); time = t }
                }
            } label: {
                Label(time.map { "About \($0)" } ?? "Time of day (optional)", systemImage: "clock")
                    .frame(minHeight: 44)
            }
        }
    }

    private func chainCard(_ chain: Chain) -> some View {
        let status = answers[chain.id]?.status ?? "notYet"
        return Card {
            Eyebrow(text: chain.number.isEmpty ? chain.name : "\(chain.number) · \(chain.name)")
            Picker(chain.name, selection: statusBinding(chain)) {
                Text("Not yet").tag("notYet")
                Text("Started").tag("started")
                Text("Done").tag("done")
            }
            .pickerStyle(.segmented)
            .frame(minHeight: 44)
            .accessibilityIdentifier("status-\(chain.id)")
            if status == "started" {
                if chain.ask == "pieces" { pieces(chain) } else { scenes(chain) }
            }
        }
    }

    /// The pictured scenes of a chain; he taps the last one he remembers.
    private func scenes(_ chain: Chain) -> some View {
        let steps = Engine(pack: pack).chainSteps(chain.id)
        let pick = answers[chain.id]?.pick
        return VStack(alignment: .leading, spacing: 10) {
            Text("Which is the last scene you remember?").font(.footnote).foregroundStyle(style.dim)
            ForEach(steps) { step in
                Button { Feedback.tap(); answers[chain.id]?.pick = step.id } label: {
                    HStack(alignment: .top, spacing: 12) {
                        if let image = loaded.picture(for: step) {
                            Image(uiImage: image).resizable().scaledToFill().frame(width: 96, height: 64).clipped()
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                        }
                        Text(step.scene ?? step.title).font(.callout).foregroundStyle(style.ink)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                        Image(systemName: pick == step.id ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(pick == step.id ? style.accent : style.dim)
                    }
                    .padding(10)
                    .frame(minHeight: 44)
                    .background(pick == step.id ? style.accent.opacity(0.15) : .clear, in: RoundedRectangle(cornerRadius: 10))
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityIdentifier("scene-\(step.id)")
            }
        }
    }

    /// Steps that go in any order; he ticks the ones he has done.
    private func pieces(_ chain: Chain) -> some View {
        let steps = Engine(pack: pack).chainSteps(chain.id).filter { !$0.final }
        let chosen = Set(answers[chain.id]?.pieces ?? [])
        return VStack(alignment: .leading, spacing: 6) {
            Text("Tick the ones you've done.").font(.footnote).foregroundStyle(style.dim)
            ForEach(steps) { step in
                Button {
                    Feedback.tap()
                    var set = chosen
                    if set.contains(step.id) { set.remove(step.id) } else { set.insert(step.id) }
                    answers[chain.id]?.pieces = steps.map(\.id).filter { set.contains($0) }
                } label: {
                    HStack {
                        Image(systemName: chosen.contains(step.id) ? "checkmark.square.fill" : "square")
                            .foregroundStyle(chosen.contains(step.id) ? style.accent : style.dim)
                        Text("\(step.title) · \(pack.area(step.area)?.name ?? step.area)").foregroundStyle(style.ink)
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
            }
        }
    }

    private func statusBinding(_ chain: Chain) -> Binding<String> {
        Binding(get: { answers[chain.id]?.status ?? "notYet" },
                set: { value in
                    Feedback.tap()
                    var answer = answers[chain.id] ?? ChainAnswer(status: value)
                    answer.status = value
                    answers[chain.id] = answer
                })
    }

    private func loadPrevious() {
        let p = model.progress(pack.id)
        day = p.answers?.day ?? p.day
        time = p.time
        answers = p.answers?.chains ?? [:]
    }

    private func finish() {
        let chosen = answers.filter { chain, _ in pack.chains.first { $0.id == chain }.map { ($0.fromDay ?? 0) <= day } ?? false }
        model.applySpot(SpotAnswers(day: day, chains: chosen), time: time, pack: pack)
        Feedback.success()
        path.removeAll()
    }
}
