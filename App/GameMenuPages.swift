import SwiftUI

extension GameMenuHome {
    // MARK: The strip of the guide's other pages

    func pageItems(_ progress: GameProgress) -> [MenuBarItem] {
        var items: [MenuBarItem] = []
        if progress.isReplay {
            items.append(MenuBarItem(label: "Done", full: "What I've done", icon: "checklist", id: "replay-check", route: .replayCheck))
            items.append(MenuBarItem(label: "Missed", full: "Everything I missed", icon: "tray", id: "Everything I missed", route: .missed))
        } else {
            items.append(MenuBarItem(label: "My spot", full: "Find my spot", icon: "location.viewfinder", id: "find-my-spot", route: .findSpot))
        }
        // Lightning Returns has its tally in the hint bar, which opens the same page.
        if style.lookKind != .lr {
            items.append(MenuBarItem(label: "Progress", full: "All progress", icon: "list.bullet", id: "Side quests and progress", route: .sideQuests))
        }
        items.append(MenuBarItem(label: "Ask", full: "Ask a question", icon: "magnifyingglass", id: "Ask a question", route: .ask))
        if pack.hasMaps && style.lookKind != .rebirth {
            items.append(MenuBarItem(label: "Map", full: "Quest map", icon: "map", id: "open-map", route: .map(nil)))
        }
        if !(pack.guides ?? []).isEmpty {
            items.append(MenuBarItem(label: "Bosses", full: "Bosses and builds", icon: "shield", id: "bosses-and-builds", route: .guides))
        }
        if pack.facts.contains(where: { $0.title != nil }) || pack.difficulties != nil {
            items.append(MenuBarItem(label: "How", full: "How the game works", icon: "book", id: "how-it-works", route: .howItWorks))
        }
        items.append(MenuBarItem(label: "Stats", full: "My stats", icon: "chart.bar", id: "My stats", route: .stats))
        return items
    }
}
