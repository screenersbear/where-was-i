import SwiftUI

/// QUEST INFORMATION: label rails for client, location and reward, then the objectives.
struct LRInfoPanel<Actions: View>: View {
    let info: MenuInfo
    let actions: Actions

    init(info: MenuInfo, @ViewBuilder actions: () -> Actions) {
        self.info = info
        self.actions = actions()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text("QUEST INFORMATION").font(.custom("AvenirNext-HeavyItalic", size: 15)).tracking(2).foregroundStyle(.white)
                KinkRail(at: 0.5).stroke(LR.silver.opacity(0.7), lineWidth: 1).frame(height: 5)
            }
            Text(info.kindLabel.uppercased()).font(LR.wide(9, .heavy)).tracking(1).foregroundStyle(LR.teal)
            Text(info.entry.title).font(LR.wide(17, .semibold)).foregroundStyle(Color(hex: "#D4CFD8"))
                .fixedSize(horizontal: false, vertical: true)
            ForEach(info.facts) { rail($0.label, $0.value) }
            if let limit = info.limit { rail("Limit", limit) }
            if let note = info.note {
                Text(note).font(.custom("AvenirNext-DemiBold", size: 13)).foregroundStyle(Color(hex: "#E8A0AE"))
                    .fixedSize(horizontal: false, vertical: true)
            }
            MenuHours(info: info)
            if let warning = info.warning { PointOfNoReturn(text: warning) }
            if !info.objectives.isEmpty {
                Text("OBJECTIVES").font(LR.wide(11, .heavy)).tracking(1.5).foregroundStyle(LR.dim).padding(.top, 4)
                ForEach(info.objectives) { o in objective(o) }
            }
            actions.padding(.top, 4)
        }
        .padding(12)
        .background(Color.black.opacity(0.55))
        .overlay(alignment: .top) { Rectangle().fill(LR.silver.opacity(0.6)).frame(height: 1) }
        .overlay(alignment: .bottom) { Rectangle().fill(LR.silver.opacity(0.6)).frame(height: 1) }
        .padding(.leading, 18)
    }

    /// An italic label on a rail that slopes into a dark value band, like Client and Reward in the game.
    private func rail(_ label: String, _ value: String) -> some View {
        HStack(alignment: .center, spacing: 0) {
            Text(label).font(.custom("AvenirNext-DemiBoldItalic", size: 12)).foregroundStyle(Color(hex: "#BCBAC4"))
                .frame(width: 70, alignment: .leading)
            Text(value).font(.custom("AvenirNext-Medium", size: 14)).foregroundStyle(LR.row)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 10).padding(.vertical, 5)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.black.opacity(0.6))
                .overlay(alignment: .leading) { Rectangle().fill(LR.edge).frame(width: 2) }
        }
        .accessibilityElement(children: .combine)
    }

    private func objective(_ o: MenuInfo.Objective) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: info.ticked(o.id) ? "checkmark" : "diamond.fill").font(.system(size: 9))
                .foregroundStyle(info.current(o.id) ? .white : LR.teal)
            VStack(alignment: .leading, spacing: 3) {
                Text(o.text).font(.custom("AvenirNext-Medium", size: 14))
                    .foregroundStyle(info.ticked(o.id) ? LR.dim : LR.row).fixedSize(horizontal: false, vertical: true)
                if let place = o.place {
                    Text(place.uppercased()).font(LR.wide(9, .bold)).tracking(1).foregroundStyle(LR.dim)
                }
                if let hours = o.hours { HoursLine(hours: hours, time: info.time) }
                if let missable = o.missable {
                    Text(missable).font(.custom("AvenirNext-DemiBold", size: 12)).foregroundStyle(Color(hex: "#E8A0AE"))
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("menu-objective-\(o.id + 1)")
    }
}
