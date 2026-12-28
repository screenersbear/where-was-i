import Foundation

/// Screen tests only: `-demoLook lr|rebirth|rdr2` dresses the made-up demo book in one game's look,
/// with that game's own colours (the same ones its pack carries), so each look can be checked against
/// the game's menus without putting any game's guide into the public code.
enum LookPreview {
    static func apply(_ theme: PackTheme) -> PackTheme {
        let args = ProcessInfo.processInfo.arguments
        guard args.contains("-uiTest"), let i = args.firstIndex(of: "-demoLook"), i + 1 < args.count,
              let preset = presets[args[i + 1]] else { return theme }
        return preset
    }

    /// Screen tests only: `-demoWorlds` tells the made-up chapter demo by its worlds instead, as a game without
    /// chapters or a quest log would, so Find my spot's world questions can be checked.
    static func apply(_ pack: Pack) -> Pack {
        guard ProcessInfo.processInfo.arguments.contains("-demoWorlds"), pack.id == "demo-chapters",
              let chapters = pack.chapters else { return pack }
        var pack = pack, visits: [String: Int] = [:]
        // Its own book, so a replay saved by another test on the chapter demo isn't opened here.
        pack.id = "demo-worlds"
        pack.features.removeAll { $0 == "replay" }
        pack.story = StoryWords(unit: "world", ask: "Which world are you in?", help: "The world map names it.",
                                typeField: "Place or boss", typeHelp: "Or type the place you're in or the boss you're fighting.")
        // The last stretch goes back to the first world, so one world has two visits.
        if let home = chapters.first?.area, let last = chapters.last?.number {
            for i in pack.steps.indices where pack.steps[i].chapter == last { pack.steps[i].area = home }
        }
        pack.chapters = chapters.map { c in
            var c = c
            if c.number == chapters.last?.number, let home = chapters.first?.area { c.area = home }
            let n = visits[c.area, default: 0] + 1
            visits[c.area] = n
            c.label = (pack.area(c.area)?.name ?? c.area) + (n > 1 ? " (visit \(n))" : "")
            c.title = c.label!
            c.cue = "Battle level \(c.number * 10)"
            return c
        }
        return pack
    }

    static let presets: [String: PackTheme] = [
        "lr": PackTheme(ground: "#121B24", panel: "#1A2633", ink: "#F2F2EE", dim: "#A9B4BE",
                        accent: "#ACE4E1", accent2: "#E8A0AE", display: "Baskerville-SemiBold",
                        motif: "clock", spine: "#2A2340", look: "lr"),
        "rebirth": PackTheme(ground: "#C7C8C8", panel: "#E2E3E3", ink: "#15171A", dim: "#45484D",
                             accent: "#0B3693", accent2: "#86333B", display: "Optima-Bold",
                             motif: "streams", spine: "#1E3A2E", look: "rebirth"),
        "rdr2": PackTheme(ground: "#121214", panel: "#1E1D1C", ink: "#F1EADF", dim: "#ABA398",
                          accent: "#DBC19D", accent2: "#E0605A", display: "Copperplate-Bold",
                          motif: "journal", spine: "#4A1C1B", look: "rdr2"),
    ]
}
