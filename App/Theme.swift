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
    var display: String

    init(_ theme: PackTheme) {
        ground = Color(hex: theme.ground)
        panel = Color(hex: theme.panel)
        ink = Color(hex: theme.ink)
        dim = Color(hex: theme.dim)
        accent = Color(hex: theme.accent)
        accent2 = Color(hex: theme.accent2)
        display = theme.display
    }

    init() {
        ground = .paper; panel = .white; ink = .ink; dim = .ink.opacity(0.6)
        accent = .ink; accent2 = .ink; display = "Georgia"
    }

    func title(_ size: CGFloat) -> Font { .custom(display, size: size, relativeTo: .title) }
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

/// A full-width button in the game's colours. At least 44 points tall.
struct PackButton: View {
    @Environment(\.packStyle) private var style
    let title: String
    var icon: String?
    var filled = false
    let action: () -> Void

    var body: some View {
        Button(action: { Feedback.tap(); action() }) {
            HStack(spacing: 10) {
                if let icon { Image(systemName: icon).font(.body.weight(.light)) }
                Text(title).font(.body.weight(.medium))
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 48)
            .foregroundStyle(filled ? style.ground : style.ink)
            .background(filled ? style.accent : style.panel, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(style.accent.opacity(filled ? 0 : 0.25)))
        }
        .buttonStyle(PressStyle())
    }
}

/// A rounded panel used for cards inside a game.
struct Card<Content: View>: View {
    @Environment(\.packStyle) private var style
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) { content }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(style.panel, in: RoundedRectangle(cornerRadius: 16))
    }
}

/// Small capitals label, like the shelf title.
struct Eyebrow: View {
    @Environment(\.packStyle) private var style
    let text: String
    var body: some View {
        Text(text.uppercased()).font(.system(size: 12, weight: .bold)).tracking(1.1).foregroundStyle(style.dim)
    }
}
