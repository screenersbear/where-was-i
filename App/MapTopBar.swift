import SwiftUI

/// Rebirth's map screen top, as on the board: the one tab strip at the very top of the screen, then the way
/// back and the page's name under it, then the region band. The page hides the usual bar for this.
struct RebirthMapTop: View {
    let slots: [RebirthSlot]
    let pickTab: (RebirthSlot) -> Void
    let back: () -> Void

    var body: some View {
        VStack(spacing: 2) {
            // The same strip as the log's, with Map lit.
            RebirthTopTabs(slots: slots, selection: RebirthSlot.mapID, idPrefix: "map-tab") { slot in pickTab(slot) }
                .padding(.horizontal, 10).padding(.top, 4)
            HStack(spacing: 8) {
                Button { Feedback.tap(); back() } label: {
                    Image(systemName: "chevron.left").font(.system(size: 18, weight: .semibold)).foregroundStyle(RB.ink)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(Color.white.opacity(0.92)))
                        .overlay(Circle().strokeBorder(Color.black.opacity(0.08), lineWidth: 1))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Back")
                .accessibilityIdentifier("map-back")
                Spacer(minLength: 0)
                Text("MAP").font(.system(size: 12, weight: .bold)).tracking(1.6).foregroundStyle(RB.blue)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                Color.clear.frame(width: 44, height: 44).accessibilityHidden(true)
            }
            .padding(.horizontal, 12)
        }
    }
}

/// Lightning Returns' Day and days left, small, at the right of the map's region name, as in the log's top row
/// (the full Day plate and ring clock stay on the log).
struct LRMapDay: View {
    let day: Int
    let maxDays: Int

    var body: some View {
        let left = max(maxDays - day, 0)
        VStack(alignment: .trailing, spacing: 0) {
            Text("Day \(day)").font(.custom("AvenirNext-Medium", size: 20)).foregroundStyle(Color(hex: "#F2EEE6"))
                .lineLimit(1).fixedSize()
            Text(String(format: "%02d Days Left", left)).font(.custom("AvenirNext-Medium", size: 12)).tracking(0.5)
                .foregroundStyle(Color(hex: "#D6C49A")).lineLimit(1).fixedSize()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Day \(day) of \(maxDays), \(left) days left")
        .accessibilityIdentifier("map-day")
    }
}
