import SwiftUI

/// The way back to the shelf, drawn in the game's header row (Rebirth and Red Dead) rather than in a tall
/// bar of its own, so the quest list starts high on the page. Lightning Returns draws its own chevron.
struct ShelfButton: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style

    var body: some View {
        Button { Feedback.tap(); model.backToShelf() } label: {
            Image(systemName: "books.vertical").font(.system(size: 16, weight: .semibold))
                .foregroundStyle(ink)
                .frame(width: 40, height: 40)
                .background(Circle().fill(plate))
                .overlay(Circle().strokeBorder(edge, lineWidth: 1))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("Back to the shelf")
        .accessibilityIdentifier("back-to-shelf")
    }

    private var ink: Color { style.lookKind == .rebirth ? RB.blue : MapInk.parchment }
    private var plate: Color { style.lookKind == .rebirth ? Color.white.opacity(0.92) : Color(hex: "#1B1A19") }
    private var edge: Color { style.lookKind == .rebirth ? Color.black.opacity(0.08) : RD.rule.opacity(0.6) }
}

/// The menu's extras folded into one strip under the header: the guide's other pages, the playthrough
/// switch, "Previously" and the don't-miss hints. Closed, it's one line ("Previously: … · Don't miss: 2"),
/// so the quest list starts right under the header and tabs, as in the game. Open by default only until he
/// has told the guide where he is.
struct MenuExtras<Content: View>: View {
    @Environment(\.packStyle) private var style
    /// The last thing he did, for the closed line. nil leaves it out.
    let recap: String?
    /// How many don't-miss hints are here. 0 leaves it out.
    let hints: Int
    @Binding var open: Bool
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                Feedback.tap()
                withAnimation(Motion.calm) { open.toggle() }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "square.grid.2x2").font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(ink).frame(width: 20).accessibilityHidden(true)
                    summaryLine
                    Spacer(minLength: 4)
                    Image(systemName: open ? "chevron.up" : "chevron.down").font(.system(size: 12, weight: .bold))
                        .foregroundStyle(ink).accessibilityHidden(true)
                }
                .padding(.horizontal, 10)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background { ground }
                .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Menu and notes. \(spoken)")
            .accessibilityValue(open ? "Open" : "Closed")
            .accessibilityHint(open ? "Fold the menu away" : "Show the menu, Previously and the hints")
            .accessibilityIdentifier("menu-extras")
            if open {
                VStack(alignment: .leading, spacing: 12) { content }
                    .transition(.opacity)
            }
        }
    }

    private var font: Font {
        switch style.lookKind {
        case .lr: return .custom("AvenirNext-Italic", size: 14)
        case .rdr2: return RD.cond(15, "Medium")
        default: return RB.font(14, "Medium")
        }
    }

    private var ink: Color {
        switch style.lookKind {
        case .lr: return LR.row
        case .rebirth: return RB.ink
        case .rdr2: return RD.white
        case .plain: return style.ink
        }
    }

    @ViewBuilder
    private var ground: some View {
        switch style.lookKind {
        case .lr:
            Color.black.opacity(0.55)
                .overlay(alignment: .bottom) { Rectangle().fill(LR.silver.opacity(0.4)).frame(height: 1) }
        case .rebirth:
            RoundedRectangle(cornerRadius: 4).fill(RB.frost.opacity(0.92))
        case .rdr2:
            Color(hex: "#101012")
                .overlay(alignment: .top) { Rectangle().fill(RD.rule.opacity(0.6)).frame(height: 1) }
                .overlay(alignment: .bottom) { Rectangle().fill(RD.rule.opacity(0.6)).frame(height: 1) }
        case .plain:
            style.panel
        }
    }

    /// The closed strip's one line. The recap gives way first, so the hint count always shows whole.
    private var summaryLine: some View {
        HStack(spacing: 6) {
            if let recap, !recap.isEmpty {
                Text("Previously: \(recap)").font(font).foregroundStyle(ink).lineLimit(1).truncationMode(.tail)
            }
            if hints > 0 {
                if recap?.isEmpty == false { Text("·").font(font).foregroundStyle(ink) }
                Text("Don't miss: \(hints)").font(font).foregroundStyle(ink).lineLimit(1).fixedSize().layoutPriority(1)
            }
            if (recap ?? "").isEmpty && hints == 0 {
                Text("Menu: my spot, ask, stats and more").font(font).foregroundStyle(ink).lineLimit(1)
            }
        }
    }

    private var spoken: String {
        var parts: [String] = []
        if let recap, !recap.isEmpty { parts.append("Previously: \(recap)") }
        if hints > 0 { parts.append("Don't miss: \(hints)") }
        return parts.isEmpty ? "My spot, ask, stats and more" : parts.joined(separator: ". ")
    }
}
