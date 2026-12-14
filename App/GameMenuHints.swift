import SwiftUI

extension GameMenuHome {
    // MARK: The hints along the bottom, about the entry the cursor is on

    func hints(_ shown: MenuShown) -> [MenuHint] {
        var list: [MenuHint] = []
        if style.lookKind == .lr, let tab = shown.tab {
            // Lightning Returns keeps the tab's tally at the left; it opens all progress.
            let name = MenuTab.short(tab.title)
            list.append(MenuHint(id: "Side quests and progress", label: "\(name) \(shown.count.done) / \(shown.count.total)",
                                 full: "\(name), \(shown.count.done) of \(shown.count.total) done. All progress",
                                 glyph: "circle", lead: true, action: { path.append(.sideQuests) }))
        }
        if let e = shown.picked, e.state != .later {
            list.append(MenuHint(id: "menu-ask", label: "Ask", full: "Ask about \(e.title)", glyph: "triangle",
                                 action: { asking = e }))
        } else {
            list.append(MenuHint(id: "menu-ask", label: "Ask", full: "Ask a question", glyph: "triangle",
                                 action: { path.append(.ask) }))
        }
        if let e = shown.picked, let map = showOnMap(e) {
            list.append(MenuHint(id: "menu-map", label: "Show on map", full: "Show \(e.title) on the map",
                                 glyph: style.lookKind == .rdr2 ? "square" : "circle", action: map))
        }
        if style.lookKind == .rdr2 {
            list.append(MenuHint(id: "menu-back", label: "Back", full: "Back to the shelf", glyph: "circle",
                                 action: { model.backToShelf() }))
        }
        return list
    }

    func askSheet(_ entry: LogEntry) -> some View {
        NavigationStack {
            ScrollView { PageAsk(loaded: loaded, id: entry.id).padding(20) }
                .background(style.ground.ignoresSafeArea())
                .navigationTitle(entry.title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { Feedback.tap(); asking = nil }.frame(minHeight: 44)
                    }
                }
        }
        .environment(\.packStyle, style)
        .environmentObject(model)
        .presentationDetents([.medium, .large])
        .preferredColorScheme(style.scheme)
    }
}
