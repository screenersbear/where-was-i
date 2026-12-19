import SwiftUI

/// QUEST INFORMATION: the title with its difficulty, what to do, then Client, Where, Opens and Reward
/// on rails that step down at 45 degrees, like the game's own panel.
struct LRInfoPanel<Actions: View>: View {
    let info: MenuInfo
    let timing: AnyView?
    let actions: Actions

    init(info: MenuInfo, timing: AnyView? = nil, @ViewBuilder actions: () -> Actions) {
        self.info = info
        self.timing = timing
        self.actions = actions()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 5) {
                Text("QUEST INFORMATION").font(LR.wide(17, .regular)).tracking(3).foregroundStyle(.white)
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .accessibilityAddTraits(.isHeader)
                Rectangle().fill(LR.silver.opacity(0.6)).frame(height: 1).padding(.trailing, 40)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(info.kindLabel.uppercased()).font(LR.wide(9, .heavy)).tracking(1).foregroundStyle(LR.teal)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(info.entry.title).font(.custom("AvenirNext-Italic", size: 22)).foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    if let stars = info.stars, stars > 0 {
                        Text("Difficulty: " + String(repeating: "★", count: min(stars, 3)))
                            .font(.custom("AvenirNext-Regular", size: 13)).foregroundStyle(LR.row)
                            .fixedSize()
                            .accessibilityLabel("Difficulty \(min(stars, 3)) of 3")
                    }
                }
                Rectangle().fill(LR.silver.opacity(0.4)).frame(height: 1).padding(.trailing, 60)
                if let timing { timing }
            }
            .padding(.leading, 10)
            if !info.objectives.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(info.objectives) { o in objective(o) }
                }
                .padding(.leading, 10)
            }
            VStack(alignment: .leading, spacing: 2) {
                ForEach(info.facts) { rail($0.label, $0.value) }
                if let limit = info.limit { rail("Days", limit) }
            }
            if let note = info.note {
                Text(note).font(.custom("AvenirNext-DemiBold", size: 13)).foregroundStyle(Color(hex: "#E8A0AE"))
                    .fixedSize(horizontal: false, vertical: true)
            }
            MenuHours(info: info)
            if let warning = info.warning { PointOfNoReturn(text: warning) }
            actions.padding(.top, 4)
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 4)
        .background {
            Color.black.opacity(0.35).padding(.horizontal, -14)
        }
    }

    /// An italic label over a thin rail that steps down to run under the value, like Client and Reward in the game.
    private func rail(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(label).font(.custom("AvenirNext-Italic", size: 13)).foregroundStyle(Color(hex: "#BCBAC4"))
                .frame(width: 84, alignment: .leading)
            Text(value).font(.custom("AvenirNext-Medium", size: 15)).foregroundStyle(LR.row)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.top, 6).padding(.bottom, 9)
        .overlay(alignment: .bottom) {
            StepRail(x: 84).stroke(LR.silver.opacity(0.45), lineWidth: 1).frame(height: 7)
        }
        .accessibilityElement(children: .combine)
    }

    /// One thing to do, in the description's place: the text, and where and when when the pack knows.
    private func objective(_ o: MenuInfo.Objective) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: info.ticked(o.id) ? "checkmark" : "diamond.fill").font(.system(size: 8))
                .foregroundStyle(info.current(o.id) ? .white : LR.teal)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(o.text).font(.custom("AvenirNext-Regular", size: 15))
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
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .objectiveTap(info, o.id)
    }
}

/// What he did last, as a quiet line over the list.
struct LRHelpBar: View {
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("PREVIOUSLY").font(LR.wide(9, .bold)).tracking(1).foregroundStyle(LR.dim)
            Text(text).font(.custom("AvenirNext-Italic", size: 14)).foregroundStyle(LR.row)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 8).padding(.horizontal, 10)
        .background(LinearGradient(colors: [.black.opacity(0.6), .black.opacity(0.1)], startPoint: .leading, endPoint: .trailing))
        .accessibilityElement(children: .combine)
    }
}
