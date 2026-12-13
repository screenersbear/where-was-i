import SwiftUI

/// The few stats that matter for this game, remembered between visits.
struct StatsView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    let loaded: LoadedPack

    var body: some View {
        let p = model.progress(loaded.id)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("My stats").font(style.title(30)).foregroundStyle(style.ink)
                ForEach(loaded.pack.stats) { stat in
                    Card {
                        Eyebrow(text: stat.label)
                        if let help = stat.help { Text(help).font(.footnote).foregroundStyle(style.dim) }
                        if let options = stat.options {
                            GuideTabs(options: options.map { (value: $0, label: $0) }, selection: binding(stat.id, fallback: options.first ?? ""), id: "stat-\(stat.id)")
                        } else {
                            TextField("Not set", text: binding(stat.id, fallback: ""))
                                .keyboardType(.numberPad)
                                .padding(12)
                                .frame(minHeight: 48)
                                .background(style.ground.opacity(0.5), in: GuideShape())
                                .foregroundStyle(style.ink)
                        }
                    }
                }
                PackButton(title: "These are right", icon: "checkmark", filled: true) {
                    model.update(loaded.id) { $0.statsCheckedAt = Date() }
                    model.notice = "Stats saved."
                }
                if let checked = p.statsCheckedAt {
                    Text("Last checked \(checked.formatted(.relative(presentation: .named)))").font(.footnote).foregroundStyle(style.dim)
                }
            }
            .padding(20)
        }
        .navigationTitle("My stats")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func binding(_ id: String, fallback: String) -> Binding<String> {
        Binding(get: { model.progress(loaded.id).stats[id] ?? fallback },
                set: { v in
                    Feedback.tap()
                    model.update(loaded.id) { $0.stats[id] = v.isEmpty ? nil : v }
                })
    }
}
