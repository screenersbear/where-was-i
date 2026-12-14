import SwiftUI

/// The strip beside the map: the legend on one side, wrapping onto a second line when it needs to,
/// zoom buttons on the other. It sits outside the map (above it in Red Dead, under it elsewhere), or, in Rebirth,
/// on top of the map: there the legend lets taps through to the marks under it and the zoom buttons get a plate.
struct MapStrip: View {
    @Environment(\.packStyle) private var style
    let marks: [MapMark]
    /// Some marks are drawn as one group with a count at this zoom.
    var crowded = false
    /// A waypoint flag is on one of the marks.
    var waypoint = false
    /// On top of the map rather than beside it.
    var floating = false
    let zoom: (CGFloat) -> Void

    var body: some View {
        HStack(spacing: 8) {
            MapLegend(marks: marks, crowded: crowded, waypoint: waypoint).padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .allowsHitTesting(!floating)
            zoomButton("minus.magnifyingglass", label: "Zoom out", id: "map-zoom-out") { zoom(1 / 1.6) }
            zoomButton("plus.magnifyingglass", label: "Zoom in", id: "map-zoom-in") { zoom(1.6) }
        }
        .padding(.horizontal, 12)
        .background { if !floating { stripGround } }
    }

    private func zoomButton(_ icon: String, label: String, id: String, action: @escaping () -> Void) -> some View {
        Button { Feedback.tap(); action() } label: {
            Image(systemName: icon).font(.system(size: 17, weight: .semibold)).foregroundStyle(stripInk)
                .frame(width: 44, height: 44)
                .background { if floating { Circle().fill(.white.opacity(0.92)).padding(3) } }
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }

    private var stripInk: Color {
        switch style.lookKind {
        case .lr: return LR.row
        case .rebirth: return RB.ink
        case .rdr2: return RD.white
        case .plain: return style.ink
        }
    }

    @ViewBuilder
    private var stripGround: some View {
        switch style.lookKind {
        case .lr: Color.black.opacity(0.55)
        case .rebirth: RB.panel.opacity(0.7)
        case .rdr2: Color(hex: "#1B1A19")
        case .plain: style.panel.opacity(0.6)
        }
    }
}

/// Red Dead's map sits in a double-line frame; the others get a thin rule top and bottom.
struct MapFrame: View {
    @Environment(\.packStyle) private var style

    var body: some View {
        switch style.lookKind {
        case .rdr2:
            Rectangle().strokeBorder(MapInk.rdBrown, lineWidth: 2)
                .overlay(Rectangle().strokeBorder(MapInk.rdBrown.opacity(0.5), lineWidth: 1).padding(5))
        case .lr:
            VStack { Rectangle().fill(LR.silver.opacity(0.5)).frame(height: 1); Spacer(); Rectangle().fill(LR.silver.opacity(0.5)).frame(height: 1) }
        default:
            Rectangle().strokeBorder(style.ink.opacity(0.15), lineWidth: 1)
        }
    }
}
