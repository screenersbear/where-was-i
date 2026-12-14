import SwiftUI

/// A mission bar: grey, the title in white condensed letters, a gold medal once done or an empty dashed
/// ring until then, "Next" beside the one the guide sends him to, and a red outline on the picked one.
struct RDRRow: View {
    let entry: LogEntry
    let selected: Bool
    var isNext = false
    var timing: AnyView? = nil

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(entry.title).font(RD.cond(18, "Medium")).foregroundStyle(entry.state == .later ? RD.dim : RD.white)
                    .multilineTextAlignment(.leading).lineLimit(2)
                switch entry.state {
                case .started: Text("ACTIVE").font(RD.cond(11, "Bold")).tracking(1).foregroundStyle(.white)
                case .later: Text("LOCKED").font(RD.cond(11, "Bold")).tracking(1).foregroundStyle(RD.dim)
                case .open:
                    if entry.missable != nil { Text("MISSABLE").font(RD.cond(11, "Bold")).tracking(1).foregroundStyle(RD.dim) }
                case .done: EmptyView()
                }
            }
            Spacer(minLength: 4)
            if let timing { timing }
            if isNext && entry.state != .done {
                Text("Next").font(RD.cond(14, "Medium")).foregroundStyle(RD.dim)
            }
            medal.frame(width: 26, height: 26).accessibilityHidden(true)
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .frame(minHeight: 52)
        .background(Color(hex: "#3A3938"))
        .overlay(Rectangle().strokeBorder(selected ? Look.rdrRed : .clear, lineWidth: 2.5))
        .contentShape(Rectangle())
        .accessibilityValue(entry.state == .done ? "Done" : isNext ? "Next" : "")
    }

    @ViewBuilder
    private var medal: some View {
        switch entry.state {
        case .done:
            ZStack {
                Circle().fill(Color(hex: "#D9A441"))
                Circle().strokeBorder(Color(hex: "#F6D58E"), lineWidth: 2).padding(4)
            }
        case .started:
            ZStack {
                Circle().strokeBorder(Look.rdrRed, lineWidth: 2)
                Image(systemName: "star.fill").font(.system(size: 11)).foregroundStyle(Color(hex: "#E0605A"))
            }
        case .later:
            Image(systemName: "lock.fill").font(.system(size: 13)).foregroundStyle(RD.dim)
        case .open:
            Circle().stroke(Color(hex: "#C0C0C0").opacity(0.75), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3])).padding(1)
        }
    }
}

/// The picked mission under the list, as the game's checklist: its title in heavy capitals, where it starts
/// and with whom, square boxes with red ticks, then the rest of what the guide knows.
struct RDRInfoPanel<Actions: View>: View {
    let info: MenuInfo
    let timing: AnyView?
    let actions: Actions

    init(info: MenuInfo, timing: AnyView? = nil, @ViewBuilder actions: () -> Actions) {
        self.info = info
        self.timing = timing
        self.actions = actions()
    }

    var body: some View {
        // As on the board: the title, one line on where it starts, then the checklist straight away, so the
        // boxes show as soon as the panel opens. When it runs and the rest of what the guide knows follow.
        VStack(alignment: .leading, spacing: 9) {
            Text(info.entry.title.uppercased()).font(RD.title(22)).foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if !startLine.isEmpty {
                Text(startLine).font(RD.cond(14, "Medium")).foregroundStyle(RD.dim).fixedSize(horizontal: false, vertical: true)
            }
            ForEach(info.objectives) { o in item(o) }
            if let timing { timing }
            let facts = info.otherFacts + (info.reward.map { [MenuInfo.Fact(label: "Reward", value: $0)] } ?? [])
            if !facts.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(facts) { f in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text(f.label.uppercased()).font(RD.cond(12, "Bold")).tracking(0.8).foregroundStyle(RD.dim)
                                .frame(width: 70, alignment: .leading)
                            Text(f.value).font(RD.cond(16, "Medium")).foregroundStyle(RD.white).fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(.top, 4)
            }
            if let note = info.note {
                Text(note).font(RD.cond(15)).foregroundStyle(Color(hex: "#E0605A")).fixedSize(horizontal: false, vertical: true)
            }
            MenuHours(info: info)
            if let warning = info.warning { PointOfNoReturn(text: warning) }
            actions.padding(.top, 4)
        }
        .padding(.top, 14).padding(.bottom, 12)
        .overlay(alignment: .top) { Rectangle().fill(RD.rule.opacity(0.5)).frame(height: 1).padding(.top, 6) }
    }

    /// "Side quest · Start at the camp · with Kieran": what it is, where it starts and who gives it.
    private var startLine: String {
        let parts = [info.kindLabel.isEmpty ? nil : info.kindLabel, info.placeName.map { "Start at \($0)" },
                     info.giver.map { "with \($0)" }].compactMap { $0 }
        return parts.joined(separator: " · ")
    }

    private func item(_ o: MenuInfo.Objective) -> some View {
        HStack(alignment: .top, spacing: 10) {
            ZStack {
                Rectangle().fill(Color(hex: "#2A2928"))
                Rectangle().strokeBorder(Color(hex: "#DADADA"), lineWidth: 1.5)
                if info.ticked(o.id) {
                    Image(systemName: "checkmark").font(.system(size: 14, weight: .heavy)).foregroundStyle(Color(hex: "#D43A3A"))
                }
            }
            .frame(width: 20, height: 20).padding(.top, 1)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(o.text).font(RD.cond(16, "Medium")).foregroundStyle(RD.white).fixedSize(horizontal: false, vertical: true)
                if let place = o.place { Text(place.uppercased()).font(RD.cond(12)).tracking(0.8).foregroundStyle(RD.dim) }
                if let hours = o.hours { HoursLine(hours: hours, time: info.time) }
                if let missable = o.missable { Text(missable).font(RD.cond(14)).foregroundStyle(Color(hex: "#E0605A")) }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(info.ticked(o.id) ? "Done" : "")
        .accessibilityIdentifier("menu-objective-\(o.id + 1)")
    }
}
