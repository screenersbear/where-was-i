import SwiftUI

/// The flag button's sheet: pick what's wrong, add a note if you like (typed or spoken), done.
/// Flags wait on the phone and go to GitHub when there's a connection.
struct FlagSheet: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @StateObject private var speech = SpeechInput()
    let packID: String
    let page: String
    @State private var category: String?
    @State private var note = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("On \(page)").font(.footnote).foregroundStyle(style.dim)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        ForEach(Flag.categories, id: \.self) { c in
                            Button { Feedback.tap(); category = c } label: {
                                Text(c).font(.callout.weight(.medium)).frame(maxWidth: .infinity, minHeight: 48)
                                    .foregroundStyle(category == c ? style.ground : style.ink)
                                    .background(category == c ? style.accent : style.panel, in: GuideShape())
                            }
                            .buttonStyle(PressStyle())
                            .accessibilityIdentifier("flag-\(c)")
                        }
                    }
                    HStack(alignment: .top, spacing: 8) {
                        TextField("Add a note (optional)", text: $note, axis: .vertical)
                            .lineLimit(3...8)
                            .padding(12)
                            .background(style.panel, in: GuideShape())
                            .foregroundStyle(style.ink)
                        Button { Feedback.tap(); speech.listening ? speech.stop() : speech.start() } label: {
                            Image(systemName: speech.listening ? "stop.circle.fill" : "mic")
                                .font(.title3.weight(.light)).frame(width: 48, height: 48)
                                .background(style.panel, in: GuideShape())
                        }
                        .accessibilityLabel(speech.listening ? "Stop listening" : "Say the note")
                    }
                    if let problem = speech.problem { Text(problem).font(.footnote).foregroundStyle(style.accent2) }
                    PackButton(title: "Flag it", icon: "flag", filled: category != nil) { send() }
                        .disabled(category == nil)
                        .opacity(category == nil ? 0.5 : 1)
                    if Keychain.loadString(key: "github-token") == nil {
                        Text("No GitHub key is set, so Flag it opens GitHub with the flag filled in. Tap Submit new issue there. It also waits in Settings on the shelf until you clear it.")
                            .font(.footnote).foregroundStyle(style.dim)
                    }
                }
                .padding(20)
            }
            .background(style.ground.ignoresSafeArea())
            .navigationTitle("Flag")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { Feedback.tap(); dismiss() }.frame(minHeight: 44)
                }
            }
            .onChange(of: speech.transcript) { _, text in if !text.isEmpty { note = text } }
        }
        .presentationDetents([.medium, .large])
    }

    private func send() {
        guard let category else { return }
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let flag = Flag(packID: packID, page: page, category: category, note: note, appVersion: version)
        model.addFlag(flag)
        if Keychain.loadString(key: "github-token") == nil, let url = FlagSender.newIssueURL(flag) {
            // No key: nothing can send it by itself, so hand him the filled-in GitHub page now.
            model.notice = "Saved on your phone. Tap Submit new issue on GitHub to send it."
            openURL(url)
        } else {
            model.notice = "Flag saved. It sends now, or as soon as you're online."
        }
        dismiss()
    }
}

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
