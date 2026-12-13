import SwiftUI
import UniformTypeIdentifiers

/// Backups and flags. Reached from the gear on the shelf.
struct SettingsView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var picking: Picking?
    @State private var pickKind: Picking = .file     // kept after the picker closes, so a folder pick stays a folder pick
    @State private var filedCheck: Flag?
    @State private var token = ""
    @State private var outsideFolder = OutsideBackup.folderName
    @State private var backups: [URL] = []
    @State private var confirmRestore: URL?

    enum Picking: Identifiable { case folder, file; var id: Int { self == .folder ? 0 : 1 } }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent("Saved", value: model.saved.savedAt.formatted(date: .abbreviated, time: .shortened))
                    Button("Back up now") {
                        Feedback.tap()
                        _ = try? model.store.backUpNow()
                        model.backUpOutside()
                        refresh()
                        model.notice = "Backed up."
                    }
                    .frame(minHeight: 44)
                    Button(outsideFolder.map { "Extra copy goes to: \($0)" } ?? "Keep an extra copy in Files (iCloud Drive)") {
                        Feedback.tap(); pickKind = .folder; picking = .folder
                    }
                    .frame(minHeight: 44)
                    Button("Restore from a file...") { Feedback.tap(); pickKind = .file; picking = .file }.frame(minHeight: 44)
                } header: {
                    Text("Progress")
                } footer: {
                    Text("Progress saves on the phone, in the iPhone backup, in the Keychain and in the Backups folder (Files > On My iPhone > Where Was I). Reinstalling over the app keeps it. If you ever delete the app, restore from the extra copy.")
                }
                Section("Backups on this phone") {
                    if backups.isEmpty { Text("None yet").foregroundStyle(.secondary) }
                    ForEach(backups, id: \.self) { url in
                        Button { Feedback.tap(); confirmRestore = url } label: {
                            HStack {
                                Text(label(for: url))
                                Spacer()
                                Text("Restore").foregroundStyle(.secondary)
                            }
                            .frame(minHeight: 44)
                        }
                    }
                }
                Section {
                    LabeledContent("Waiting to send", value: "\(model.flags.waiting.count)")
                    SecureField("GitHub key for flags", text: $token).textContentType(.password)
                        .frame(minHeight: 44)
                    Button("Save key and send") {
                        Feedback.tap()
                        Keychain.save(Data(token.utf8), key: "github-token")
                        token = ""
                        model.sendFlags()
                    }
                    .frame(minHeight: 44)
                    ForEach(model.flags.waiting) { flag in
                        Button("Open on GitHub: \(flag.issueTitle)") {
                            Feedback.tap()
                            if let url = FlagSender.newIssueURL(flag) {
                                openURL(url)
                                filedCheck = flag   // asked when he comes back, so a flag he didn't file isn't lost
                            }
                        }
                        .frame(minHeight: 44)
                    }
                } header: {
                    Text("Flags")
                } footer: {
                    Text("The Mac setup puts your GitHub key in, so flags file themselves once you're online. Without a key, open each on GitHub.")
                }
            }
            .navigationTitle("Backups and settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { Feedback.tap(); dismiss() } }
            }
            .onAppear(perform: refresh)
            .fileImporter(isPresented: Binding(get: { picking != nil }, set: { if !$0 { picking = nil } }),
                          allowedContentTypes: pickKind == .folder ? [.folder] : [.json]) { result in
                handle(result)
            }
            .confirmationDialog("Did that flag go through on GitHub?",
                                isPresented: Binding(get: { filedCheck != nil }, set: { if !$0 { filedCheck = nil } }),
                                titleVisibility: .visible) {
                Button("Yes, clear it") { if let flag = filedCheck { model.clearFlag(flag) } }
                Button("Not yet, keep it", role: .cancel) {}
            }
            .confirmationDialog("Restore this backup?", isPresented: Binding(get: { confirmRestore != nil },
                                                                              set: { if !$0 { confirmRestore = nil } }),
                                titleVisibility: .visible) {
                Button("Restore") { if let url = confirmRestore { model.restore(from: url); refresh() } }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("What you have now is kept as a backup first.")
            }
        }
    }

    private func handle(_ result: Result<URL, Error>) {
        let mode = pickKind
        picking = nil
        guard case .success(let url) = result else { return }
        if mode == .folder {
            if OutsideBackup.setFolder(url) {
                outsideFolder = OutsideBackup.folderName
                model.backUpOutside()
                model.notice = "An extra copy is now kept in \(url.lastPathComponent)."
            }
        } else {
            model.restore(from: url)
            refresh()
        }
    }

    private func refresh() { backups = model.store.backups() }

    private func label(for url: URL) -> String {
        let stamp = url.deletingPathExtension().lastPathComponent.replacingOccurrences(of: "progress-", with: "")
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyyMMdd-HHmmss"
        return f.date(from: stamp)?.formatted(date: .abbreviated, time: .shortened) ?? stamp
    }
}
