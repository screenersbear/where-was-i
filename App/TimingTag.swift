import SwiftUI

/// A small tag that says when a quest can be done, from where he is in the story: last chance (warm gold),
/// paused while its region is shut (muted), opens later (grey, with the chapter or day), or gone (red words).
/// Each tag carries its own solid ground, so its words keep their contrast on any row, picked or not.
struct TimingTag: View {
    @Environment(\.packStyle) private var style
    let timing: QuestTiming?
    /// Beside Rebirth's own "Available from Chapter" pill, which already says when a later chapter opens it.
    var besidePill = false
    /// Sits at the leading edge of a full-width column, like the information panel.
    var leading = false
    /// A row's short form on one line ("Last chance", "Back in Chapter 4"); the panel keeps the whole sentence.
    var compact = false

    var body: some View {
        if let timing, let text = timing.text, !(besidePill && timing.isLater && text.hasPrefix("Opens in")) {
            Label {
                Text(compact ? Self.short(timing, text) : text).multilineTextAlignment(.leading)
            } icon: {
                Image(systemName: icon(timing))
            }
            .font(font)
            .foregroundStyle(colors(timing).ink)
            .lineLimit(compact ? 1 : 2)
            .minimumScaleFactor(compact ? 0.8 : 1)
            .fixedSize(horizontal: false, vertical: !compact)
            .padding(.horizontal, 7).padding(.vertical, 3)
            .background(colors(timing).ground, in: Capsule())
            .frame(maxWidth: leading ? .infinity : nil, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("timing-tag")
        }
    }

    /// The short form: what's before the colon ("Last chance: gone after Chapter 2"), the part after the dot
    /// for a paused region ("Back in Chapter 4"), the part before the dot for gone ("Gone after Chapter 1").
    static func short(_ t: QuestTiming, _ text: String) -> String {
        if t.isClosing, let r = text.range(of: ":") { return String(text[..<r.lowerBound]) }
        if let r = text.range(of: " · ") {
            if t.isPausing {
                let rest = text[r.upperBound...]
                return rest.prefix(1).uppercased() + rest.dropFirst()
            }
            return String(text[..<r.lowerBound])
        }
        return text
    }

    private func icon(_ t: QuestTiming) -> String {
        if t.isClosing { return "hourglass" }
        if t.isPausing { return "pause.circle" }
        if t.isGone { return "xmark.circle" }
        return "lock"
    }

    private var font: Font {
        switch style.lookKind {
        case .lr: return .system(size: 10, weight: .bold).width(.expanded).italic()
        case .rebirth: return RB.font(11, "Bold")
        case .rdr2: return RD.cond(13, "Bold")
        case .plain: return .system(size: 11, weight: .semibold)
        }
    }

    /// Solid grounds and inks, each pair at 4.5:1 or better.
    private func colors(_ t: QuestTiming) -> (ink: Color, ground: Color) {
        let look = style.lookKind
        if t.isClosing {
            switch look {
            case .lr: return (Color(hex: "#F6E7A8"), Color(hex: "#5E4F14"))        // the game's olive-gold tags
            case .rdr2: return (Color(hex: "#2A1C0A"), Color(hex: "#CCA56A"))      // the medal's gold
            default: return (Color(hex: "#2B1D00"), Color(hex: "#F2C14E"))          // warm amber
            }
        }
        if t.isPausing {
            return look == .rdr2 ? (RD.dim, Color(hex: "#262626")) : (Color(hex: "#E6E7E8"), Color(hex: "#4A4C52"))
        }
        if t.isGone {
            switch look {
            case .lr: return (Color(hex: "#FF9C9C"), Color.black)
            case .rdr2: return (Color(hex: "#F07A72"), Color(hex: "#141414"))
            default: return (Color(hex: "#8E2A33"), Color.white)
            }
        }
        return look == .lr ? (Color(hex: "#DDE3E8"), Color(hex: "#3A4652")) : (Color.white, Color(hex: "#6E7076"))
    }
}
