import SwiftUI

@main
struct WhereWasIApp: App {
    @StateObject private var model = AppModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .onChange(of: scenePhase) { _, phase in
                    if phase == .background { model.backUpOutside() }
                    if phase == .active { model.sendFlags() }
                }
        }
    }
}

/// Shows the shelf, or the game he's in. Opens on the last game he used.
struct RootView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        ZStack {
            if let loaded = model.currentPack {
                PackRootView(loaded: loaded)
                    .id(loaded.id)
                    .transition(.opacity)
            } else {
                ShelfView()
                    .transition(.opacity)
            }
        }
        .animation(Motion.calm, value: model.currentPackID)
        .overlay(alignment: .bottom) {
            // At the bottom, clear of the flag and Shelf buttons, and gone by itself after a while.
            if let note = model.notice {
                NoticeBanner(text: note) { model.notice = nil }
                    .padding(.bottom, 8)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .task(id: note) {
                        try? await Task.sleep(for: .seconds(5 + Double(note.count) / 20))
                        if model.notice == note { withAnimation(Motion.calm) { model.notice = nil } }
                    }
            }
        }
    }
}

struct NoticeBanner: View {
    let text: String
    let close: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Text(text).font(.footnote).foregroundStyle(Color.ink)
            Spacer(minLength: 8)
            Button(action: { Feedback.tap(); close() }) {
                Image(systemName: "xmark").font(.footnote.weight(.semibold))
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Close")
        }
        .padding(.leading, 16)
        .background(Color.paper, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.ink.opacity(0.15)))
        .padding(.horizontal, 16)
        .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
    }
}
