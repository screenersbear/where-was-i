import SwiftUI

/// How the quest map's screen is put together.
/// Rebirth (floating): as in the game's own Map tab, the map runs edge to edge under the region's band and the
/// panel, down past the home bar, and its legend sits on top of it. The map is told how much of its top and
/// bottom those parts cover, so a mark can always be brought clear of them.
/// The others: the region's name, then the map in its own box, then the panel, one under the other.
struct MapScreenLayout<Top: View, Header: View, Map: View, Bottom: View>: View {
    let floating: Bool
    @ViewBuilder let top: Top
    @ViewBuilder let header: Header
    /// The map, given how much of it the band above and the panel below cover.
    @ViewBuilder let map: (EdgeInsets) -> Map
    @ViewBuilder let bottom: Bottom

    @State private var headerHeight: CGFloat = 0
    @State private var mapBottom: CGFloat = 0
    @State private var panelTop: CGFloat = 0

    var body: some View {
        VStack(spacing: 0) {
            top
            if floating { floatingBody } else { stackedBody }
        }
    }

    private var stackedBody: some View {
        VStack(spacing: 0) {
            header
            map(EdgeInsets())
            bottom
        }
    }

    private var floatingBody: some View {
        let covered = EdgeInsets(top: headerHeight, leading: 0, bottom: max(mapBottom - panelTop, 0), trailing: 0)
        return ZStack(alignment: .top) {
            map(covered)
                .ignoresSafeArea(edges: .bottom)
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY } action: { mapBottom = $0 }
            VStack(spacing: 0) {
                header
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }
                Spacer(minLength: 0)
                bottom
                    .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { panelTop = $0 }
            }
        }
    }
}
