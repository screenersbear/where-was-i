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
            Text(pack.story?.typeHelp ?? "Open your quest log in the game and type any quest name you see there.")
                .font(.callout).foregroundStyle(style.dim)
            TextField(pack.story?.typeField ?? "Quest name", text: $typed)
                .focused($typing)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .padding(12).frame(minHeight: 48)
                .background(style.ground.opacity(0.5), in: GuideShape())
                .foregroundStyle(style.ink)
                .accessibilityIdentifier("questlog-field")
                .onChange(of: typed) { _, _ in picked = nil }
            if !typed.isEmpty && typed.count >= 3 && matches.isEmpty {
                Text(pack.story == nil ? "No quest by that name in this guide. Check the spelling, or tell Claude it's missing."
                     : "Nothing by that name in the story. Check the spelling, or pick your \(pack.storyUnit) instead.")
                    .font(.footnote).foregroundStyle(style.accent2)
            }
            ForEach(matches, id: \.id) { hit in row(hit) }
        }
    }

    private func row(_ hit: Search.Hit) -> some View {
        // A place can come up on more than one visit, so a story match says which visit it is.
        let visit = pack.story == nil ? nil : pack.step(hit.id)?.chapter.map { pack.chapterName($0) }
        let area = visit ?? (pack.step(hit.id)?.area ?? pack.quest(hit.id)?.area).flatMap { pack.area($0)?.name } ?? ""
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
                PackButton(title: pack.story == nil ? "I'm on this" : "I'm here", icon: "location", filled: true) { place(hit, finished: false) }
                    .accessibilityIdentifier("place-on")
                PackButton(title: "I finished it", icon: "checkmark") { place(hit, finished: true) }
                    .accessibilityIdentifier("place-done")
            }
        }
        .ruled(style.ink)
    }

    private func place(_ hit: Search.Hit, finished: Bool) {
        if pack.story != nil, let step = pack.step(hit.id) {
            // He's telling us where he is now, so this can move him back as well as on.
            let engine = Engine(pack: pack)
            model.applySpot(engine.spot(on: finished ? engine.partAfter(step) : step), time: nil, pack: pack)
        } else {
            model.place(hit.id, finished: finished, pack: pack)
        }
        placed()
    }
}
