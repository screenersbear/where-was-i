import SwiftUI

/// The fastest way to find his spot: he reads a quest name off his game's quest log and types it.
/// Each match offers "I'm on this" and "I finished this", which place him and everything before it.
struct QuestLogPlace: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    let loaded: LoadedPack
    var placed: () -> Void
    @State private var typed = ""
    @State private var picked: String?
    @FocusState private var typing: Bool

    private var pack: Pack { loaded.pack }
    private var matches: [Search.Hit] {
        typed.trimmingCharacters(in: .whitespaces).count < 3 ? [] : Search.names(typed, in: pack)
    }

    var body: some View {
        Card {
            Eyebrow(text: "Read it off your screen")
            Text("Open your quest log in the game and type any quest name you see there.")
                .font(.callout).foregroundStyle(style.dim)
            TextField("Quest name", text: $typed)
                .focused($typing)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .padding(12).frame(minHeight: 48)
                .background(style.ground.opacity(0.5), in: GuideShape())
                .foregroundStyle(style.ink)
                .accessibilityIdentifier("questlog-field")
                .onChange(of: typed) { _, _ in picked = nil }
            if !typed.isEmpty && typed.count >= 3 && matches.isEmpty {
                Text("No quest by that name in this guide. Check the spelling, or flag it as missing.")
                    .font(.footnote).foregroundStyle(style.accent2)
            }
            ForEach(matches, id: \.id) { hit in row(hit) }
        }
    }

    private func row(_ hit: Search.Hit) -> some View {
        let area = (pack.step(hit.id)?.area ?? pack.quest(hit.id)?.area).flatMap { pack.area($0)?.name } ?? ""
        let open = picked == hit.id
        return VStack(alignment: .leading, spacing: 10) {
            Button {
                Feedback.tap(); typing = false
                withAnimation(Motion.quick) { picked = open ? nil : hit.id }
            } label: {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(hit.title).font(style.title(17)).foregroundStyle(style.ink).multilineTextAlignment(.leading)
                        Text([hit.kind == .step ? "STORY" : "SIDE QUEST", area.uppercased()].filter { !$0.isEmpty }
                            .joined(separator: " · "))
                            .font(.caption2.weight(.semibold)).tracking(1).foregroundStyle(style.accent)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: open ? "chevron.up" : "chevron.down").foregroundStyle(style.dim)
                }
                .frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
            .accessibilityIdentifier("questlog-\(hit.id)")
            if open {
                HStack(spacing: 10) {
                    PackButton(title: "I'm on this", icon: "location", filled: true) { place(hit, finished: false) }
                        .accessibilityIdentifier("place-on")
                    PackButton(title: "I finished it", icon: "checkmark") { place(hit, finished: true) }
                        .accessibilityIdentifier("place-done")
                }
            }
        }
        .ruled(style.ink)
    }

    private func place(_ hit: Search.Hit, finished: Bool) {
        model.place(hit.id, finished: finished, pack: pack)
        placed()
    }
}
