import SwiftUI

/// An arrow to the region before or after, 44 points to tap even where it's drawn small.
struct RegionArrow: View {
    let areas: [Area]
    let to: Int
    let back: Bool
    let ink: Color
    var size: CGFloat = 15
    /// Draw a faint round plate under the arrow, so the whole 44 point target reads as a button.
    var plate = false
    let pick: (String) -> Void

    var body: some View {
        let ok = areas.indices.contains(to)
        Button { if ok { Feedback.tap(); pick(areas[to].id) } } label: {
            Image(systemName: back ? "chevron.left" : "chevron.right").font(.system(size: size, weight: .bold))
                .foregroundStyle(ink)
                .frame(width: 44, height: 44)
                .background { if plate { Circle().fill(ink.opacity(0.08)).padding(3) } }
                .opacity(ok ? 1 : 0.3)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .disabled(!ok)
        .accessibilityLabel(back ? "Region before" : "Next region")
        .accessibilityIdentifier(back ? "log-region-prev" : "log-region-next")
    }
}

/// A dot for each region, the picked one larger.
struct RegionDots: View {
    let areas: [Area]
    let picked: String
    let ink: Color
    var on: Color? = nil

    var body: some View {
        HStack(spacing: 6) {
            ForEach(areas) { a in
                if a.id == picked {
                    Image(systemName: "diamond.fill").font(.system(size: 9)).foregroundStyle(on ?? ink)
                } else {
                    Circle().fill(ink.opacity(0.45)).frame(width: 5, height: 5)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// The guide's other pages, in a strip under the header: icon over a short word, in the game's lettering.
struct MenuBar: View {
    @Environment(\.packStyle) private var style
    let items: [MenuBarItem]
    let go: (Route) -> Void

    var body: some View {
        HStack(spacing: 2) {
            ForEach(items) { item in
                Button { go(item.route) } label: {
                    VStack(spacing: 3) {
                        Image(systemName: item.icon).font(.system(size: 12, weight: .bold))
                            .foregroundStyle(glyphInk)
                            .frame(width: 22, height: 22)
                            .background(Circle().fill(glyph))
                        Text(style.capsTitles ? item.label.uppercased() : item.label)
                            .font(labelFont).foregroundStyle(labelInk).lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(item.full)
                .accessibilityIdentifier(item.id)
            }
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 2)
        .background { ground }
    }

    private var labelFont: Font {
        switch style.lookKind {
        case .lr: return .system(size: items.count > 5 ? 9 : 10, weight: .heavy).width(items.count > 5 ? .standard : .expanded).italic()
        case .rdr2: return .custom("AvenirNextCondensed-DemiBold", size: 13)
        default: return .custom("AvenirNext-DemiBold", size: 11)
        }
    }

    private var labelInk: Color { style.lookKind == .lr ? Color(hex: "#E4E1E0") : .white }
    private var glyph: Color { style.lookKind == .rebirth ? .white : Color(hex: "#E4E1E0") }
    private var glyphInk: Color { style.lookKind == .rebirth ? Color(hex: "#45474F") : .black }

    @ViewBuilder
    private var ground: some View {
        switch style.lookKind {
        case .lr:
            Color.black.opacity(0.55)
                .overlay(alignment: .top) { Rectangle().fill(LR.silver.opacity(0.4)).frame(height: 1) }
                .overlay(alignment: .bottom) { Rectangle().fill(LR.silver.opacity(0.4)).frame(height: 1) }
        case .rebirth:
            PointedBar().fill(Color(hex: "#45474F"))
        default:
            Color(hex: "#101012")
                .overlay(alignment: .top) { Rectangle().fill(RD.rule.opacity(0.6)).frame(height: 1) }
                .overlay(alignment: .bottom) { Rectangle().fill(RD.rule.opacity(0.6)).frame(height: 1) }
        }
    }
}

struct MenuTab: Identifiable {
    let id: String
    let title: String
    let count: (done: Int, total: Int)
}

struct MenuBarItem: Identifiable {
    let label: String
    let full: String
    let icon: String
    let id: String
    let route: Route
}
