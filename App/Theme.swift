import SwiftUI
import UIKit

extension Color {
    init(hex: String) {
        var value: UInt64 = 0
        Scanner(string: hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))).scanHexInt64(&value)
        self.init(red: Double((value >> 16) & 0xFF) / 255,
                  green: Double((value >> 8) & 0xFF) / 255,
                  blue: Double(value & 0xFF) / 255)
    }

    /// The shelf's own colours, from his Documenting Fictions shelf.
    static let paper = Color(hex: "#FAFAF7")
    static let ink = Color(hex: "#313D45")
}

/// Calm motion, no bounce (taste.md).
enum Motion {
    static let calm = Animation.timingCurve(0.4, 0, 0.2, 1, duration: 0.28)
    static let slow = Animation.timingCurve(0.4, 0, 0.2, 1, duration: 0.4)
    static let quick = Animation.timingCurve(0.4, 0, 0.2, 1, duration: 0.12)
    /// The cover swinging open on its spine.
    static let open = Animation.timingCurve(0.45, 0.05, 0.3, 1, duration: 0.7)
}

/// A small tap on every control, so each press is felt (his rule: every click gets feedback).
enum Feedback {
    static func tap() { UISelectionFeedbackGenerator().selectionChanged() }
    static func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    static func warning() { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
}

/// The colours and type inside one game, taken from its pack.
struct PackStyle {
    var ground: Color
    var panel: Color
    var ink: Color
    var dim: Color
    var accent: Color
    var accent2: Color
    /// The book's spine on the shelf.
    var spine: Color
    /// The flat block under a raised panel or button: hard-edged depth, no blur (taste.md).
    var depth: Color
    var accentDepth: Color
    var display: String
    var motif: String?
    var look: String?
    /// Light games (Rebirth's frosted menus) get light system controls; the rest stay dark.
    var scheme: ColorScheme

    init(_ theme: PackTheme) {
        ground = Color(hex: theme.ground)
        panel = Color(hex: theme.panel)
        ink = Color(hex: theme.ink)
        dim = Color(hex: theme.dim)
        accent = Color(hex: theme.accent)
        accent2 = Color(hex: theme.accent2)
        spine = Color(hex: theme.spine ?? theme.ground)
        depth = Color(hex: theme.ground, darker: 0.45)
        accentDepth = Color(hex: theme.accent, darker: 0.45)
        display = theme.display
        motif = theme.motif
        look = theme.look
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(ground).getRed(&r, green: &g, blue: &b, alpha: &a)
        scheme = (0.2126 * r + 0.7152 * g + 0.0722 * b) > 0.5 ? .light : .dark
    }

    init() {
        ground = .paper; panel = .white; ink = .ink; dim = .ink.opacity(0.6)
        accent = .ink; accent2 = .ink; spine = .ink; depth = Color(hex: "#E1E1DC"); accentDepth = .ink
        display = "Georgia"; motif = nil; look = nil; scheme = .light
    }

    /// A page title in the game's own lettering: wide italic capitals in Lightning Returns, Avenir in
    /// Rebirth, Futura's condensed capitals in Red Dead; the pack's display face otherwise.
    func title(_ size: CGFloat) -> Font {
        switch lookKind {
        case .lr: return .system(size: size * 0.78, weight: .heavy).width(.expanded).italic()
        case .rebirth: return .custom("AvenirNext-Bold", size: size * 0.86, relativeTo: .title)
        case .rdr2: return .custom("Futura-CondensedExtraBold", size: size, relativeTo: .title)
        case .plain: return .custom(display, size: size, relativeTo: .title)
        }
    }
}

extension Color {
    /// The same colour with its brightness taken down by `darker` (0 to 1), for flat printed depth.
    init(hex: String, darker: CGFloat) {
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(Color(hex: hex)).getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        self.init(uiColor: UIColor(hue: h, saturation: s, brightness: b * (1 - darker), alpha: 1))
    }
}

extension EnvironmentValues {
    @Entry var packStyle = PackStyle()
}

/// Buttons dim and shrink a little while pressed, so the press is seen as well as felt.
struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.6 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(Motion.calm, value: configuration.isPressed)
    }
}
