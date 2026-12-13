import SwiftUI

/// Shown when he has finished the area he was in and the game leaves the next one up to him
/// (Lightning Returns' four lands). One row per area he could start, in no fixed order: he picks,
/// and that area's first step becomes the one he's on.
struct AreaChoiceCard: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    let loaded: LoadedPack
    let starts: [Step]
    let progress: GameProgress
    @Binding var path: [Route]

    var body: some View {
        Card {
            Eyebrow(text: "Pick your next area")
            Text("That area's done. These are all open now, and the game lets you take them in any order.")
                .foregroundStyle(style.ink).fixedSize(horizontal: false, vertical: true)
            ForEach(starts, id: \.id) { step in
                Rectangle().fill(style.accent.opacity(0.3)).frame(height: 1)
                row(step)
            }
        }
        .accessibilityIdentifier("area-choices")
    }

    private func row(_ step: Step) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text((loaded.pack.area(step.area)?.name ?? step.area).uppercased())
                .font(.system(size: 11, weight: .semibold)).tracking(1.2).foregroundStyle(style.dim)
            Text(step.title).font(style.title(20)).foregroundStyle(style.ink)
                .fixedSize(horizontal: false, vertical: true)
            if let hours = step.hours { HoursLine(hours: hours, time: progress.time) }
            HStack(spacing: 10) {
                PackButton(title: "Start here", icon: "flag", filled: true) {
                    model.setStarted(step.id, true, pack: loaded.pack)
                }
                .accessibilityIdentifier("area-start-\(step.id)")
                PackButton(title: "Where?", icon: "map") { path.append(.step(step.id)) }
                    .accessibilityIdentifier("area-where-\(step.id)")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("area-choice-\(step.id)")
    }
}
