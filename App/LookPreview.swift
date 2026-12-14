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
