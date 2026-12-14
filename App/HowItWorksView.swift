import SwiftUI

/// How the game works: getting stronger, time, money and shops, fights, saving. The guidance for
/// his difficulty comes first, and he can change the difficulty here.
struct HowItWorksView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    let loaded: LoadedPack

    private static let order = ["getting-stronger", "time", "days", "hours", "money-and-shops", "healing-and-items",
                                "combat", "difficulty", "hard-mode", "travel", "saving"]

    var body: some View {
        let pack = loaded.pack
        let level = model.progress(pack.id).difficulty
        let facts = pack.facts.filter { $0.title != nil && $0.applies(to: level) }
        let topics = Array(Set(facts.map(\.topic))).sorted {
            (Self.order.firstIndex(of: $0) ?? 99, $0) < (Self.order.firstIndex(of: $1) ?? 99, $1)
        }
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("How the game works").font(style.title(30)).foregroundStyle(style.ink)
                    .accessibilityIdentifier("how-title")
                DifficultyCard(loaded: loaded)
                ForEach(topics, id: \.self) { topic in
                    VStack(alignment: .leading, spacing: 10) {
                        Eyebrow(text: topic.replacingOccurrences(of: "-", with: " "))
                        ForEach(facts.filter { $0.topic == topic }) { fact in
                            Card {
                                Text(fact.title ?? "").font(.headline).foregroundStyle(style.ink)
                                Text(fact.text).foregroundStyle(style.ink).fixedSize(horizontal: false, vertical: true)
                                if let only = fact.difficulty, let level, only.contains(level) {
                                    Text("For \(level)").font(.caption.weight(.semibold)).foregroundStyle(style.accent)
                                }
                                if fact.sources == 1 {
                                    Text("Only one guide gives this").font(.caption).foregroundStyle(style.dim)
                                }
                            }
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("how-\(fact.id)")
                        }
                    }
                }
                if facts.isEmpty {
                    Text("This guide has no notes on how the game works yet.").foregroundStyle(style.dim)
                }
            }
            .padding(20)
        }
        .navigationTitle("How it works")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// His difficulty, or why the game doesn't have one, with a way to change it.
struct DifficultyCard: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    let loaded: LoadedPack

    var body: some View {
        let pack = loaded.pack
        Card {
            Eyebrow(text: "Your difficulty")
            if let levels = pack.difficulties {
                DifficultyChoices(loaded: loaded, levels: levels)
                Text("You can change it whenever the game lets you. The notes below follow it.")
                    .font(.footnote).foregroundStyle(style.dim)
            } else {
                Text(pack.difficultyNote ?? "This game has no difficulty setting.")
                    .foregroundStyle(style.ink).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("difficulty-note")
            }
        }
    }
}

/// One button per difficulty, in a row that wraps; the chosen one is filled.
struct DifficultyChoices: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    let loaded: LoadedPack
    let levels: [String]
    var picked: () -> Void = {}

    var body: some View {
        let current = model.progress(loaded.pack.id).difficulty
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 8)], spacing: 8) {
            ForEach(levels, id: \.self) { level in
                Button {
                    Feedback.success()
                    model.update(loaded.pack.id) { $0.difficulty = level }
                    picked()
                } label: {
                    Label(level, systemImage: current == level ? "checkmark.circle.fill" : "circle")
                        .font(.body.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .foregroundStyle(current == level ? style.ground : style.ink)
                        .background(current == level ? style.accent : style.panel, in: GuideShape())
                }
                .accessibilityIdentifier("difficulty-\(level)")
                .accessibilityAddTraits(current == level ? .isSelected : [])
            }
        }
    }
}

/// Asked once, the first time a pack with difficulties is opened.
struct DifficultyAsk: View {
    @Environment(\.packStyle) private var style
    @Environment(\.dismiss) private var dismiss
    let loaded: LoadedPack

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Which difficulty are you playing on?").font(style.title(26)).foregroundStyle(style.ink)
                .accessibilityIdentifier("difficulty-ask")
            Text("The guide's advice changes with it. You can change it later under How the game works.")
                .foregroundStyle(style.dim).fixedSize(horizontal: false, vertical: true)
            DifficultyChoices(loaded: loaded, levels: loaded.pack.difficulties ?? []) { dismiss() }
            Spacer()
        }
        .padding(24)
        .background(style.ground.ignoresSafeArea())
        .interactiveDismissDisabled()
    }
}
