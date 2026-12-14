import SwiftUI

/// One quest card: its picture (or a plain tile with the kind's mark), a gold dot for the kind and its timing
/// tag at the top left, the state pill and chapter tag at the top right, and the number and title on a dark
/// strip that turns blue when picked.
struct RebirthCard: View {
    let entry: LogEntry
    let selected: Bool
    let number: Int
    /// The chapter it belongs to, for the gold tag. nil hides the tag.
    let chapter: Int?
    /// The chapter it opens in, for the red "From Chapter" pill.
    let from: Int?
    let picture: UIImage?
    var timing: AnyView? = nil

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "diamond.fill").font(.system(size: 13)).foregroundStyle(RB.chip)
                .opacity(selected ? 1 : 0).frame(width: 14).accessibilityHidden(true)
            VStack(spacing: 0) {
                ZStack(alignment: .top) {
                    art.saturation(locked ? 0.15 : 1)
                    HStack(alignment: .top, spacing: 6) {
                        Circle().fill(locked ? Color(hex: "#B8AE8C") : RB.gold)
                            .overlay(Circle().strokeBorder(Color(hex: "#5A4512"), lineWidth: 1.5))
                            .frame(width: 18, height: 18)
                            .accessibilityHidden(true)
                        if locked { lockPill }
                        // When it can be done sits in the top-left tag slot, small, like the board's
                        // "From Chapter 12", so the title bar keeps its room.
                        if let timing { timing.layoutPriority(-1) }
                        Spacer(minLength: 0)
                        statePill
                        if let chapter { chapterTag(chapter) }
                    }
                    .padding(6)
                }
                .frame(height: 64)
                .clipped()
                HStack(spacing: 8) {
                    Text("\(number)").font(RB.font(12, "Bold")).foregroundStyle(RB.ink)
                        .frame(width: 22, height: 22).background(Circle().fill(.white))
                        .accessibilityHidden(true)
                    Text(entry.title).font(RB.font(16, "Medium")).foregroundStyle(.white)
                        .multilineTextAlignment(.leading).lineLimit(2)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 8).padding(.vertical, 6)
                .frame(minHeight: 36)
                .background(selected ? RB.pick : Color(hex: "#1E1F22").opacity(0.92))
            }
            .overlay(Rectangle().strokeBorder(selected ? Color.white : Color(hex: "#C6CAD1"), lineWidth: selected ? 2.5 : 1))
            .shadow(color: selected ? RB.glow.opacity(0.9) : .clear, radius: 6)
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }

    /// The quest's own picture when the pack has one, else a tile coloured by kind with its mark.
    @ViewBuilder
    private var art: some View {
        if let picture {
            Color.clear.overlay { Image(uiImage: picture).resizable().scaledToFill() }.clipped()
                .accessibilityHidden(true)
        } else {
            let thumb = RB.thumb(entry.kind)
            ZStack(alignment: .trailing) {
                LinearGradient(colors: thumb.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                Image(systemName: thumb.icon).font(.system(size: 30)).foregroundStyle(.white.opacity(0.28))
                    .padding(.trailing, 60)
            }
            .accessibilityHidden(true)
        }
    }

    private func chapterTag(_ n: Int) -> some View {
        VStack(spacing: -2) {
            Text("Ch").font(RB.font(10, "DemiBold"))
            Text("\(n)").font(RB.font(15, "Bold"))
        }
        .foregroundStyle(Color(hex: "#2A2008"))
        .frame(minWidth: 28).padding(.vertical, 2)
        .background(Rectangle().fill(locked ? Color(hex: "#B8AE8C") : RB.gold))
        .overlay(Rectangle().strokeBorder(Color(hex: "#5A4512").opacity(0.6), lineWidth: 1))
        .accessibilityLabel("Chapter \(n)")
    }

    private var locked: Bool { entry.state == .later }

    private var lockPill: some View {
        pill(from.map { "From Chapter \($0)" } ?? (entry.needs ?? "Not yet"), fill: Color(hex: "#8E3A41"), rim: Color(hex: "#C77A80"))
    }

    @ViewBuilder
    private var statePill: some View {
        switch entry.state {
        case .done: pill("Complete", fill: Color(hex: "#176703"), rim: Color(hex: "#8FDA55"))
        case .started: pill("In progress", fill: RB.chip, rim: RB.glow)
        case .open:
            if let m = entry.missable { pill("Missable · \(m)", fill: RB.pill, rim: Color(hex: "#9A9A9A")) }
        case .later: EmptyView()
        }
    }

    private func pill(_ text: String, fill: Color, rim: Color) -> some View {
        Text(text).font(RB.font(12, "DemiBold")).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.8)
            .padding(.horizontal, 10).padding(.vertical, 3)
            .background(Capsule().fill(fill)).overlay(Capsule().strokeBorder(rim, lineWidth: 1))
    }
}

/// The detail panel: a black pointed header with the number and title, who gives it and where with the
/// reward at the right, then each step with Done, Next or Later, and how many steps are done.
struct RebirthInfoPanel<Actions: View>: View {
    let info: MenuInfo
    let timing: AnyView?
    let actions: Actions

    init(info: MenuInfo, timing: AnyView? = nil, @ViewBuilder actions: () -> Actions) {
        self.info = info
        self.timing = timing
        self.actions = actions()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Text("\(info.number)").font(RB.font(13, "Bold")).foregroundStyle(RB.ink)
                    .frame(width: 24, height: 24).background(Circle().fill(.white))
                    .accessibilityHidden(true)
                Text(info.entry.title).font(RB.font(17, "DemiBold")).foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                Circle().fill(RB.gold).overlay(Circle().strokeBorder(Color(hex: "#5A4512"), lineWidth: 1.5))
                    .frame(width: 18, height: 18).accessibilityHidden(true)
            }
            .padding(.leading, 12).padding(.trailing, 24).padding(.vertical, 9)
            .background(PointedBar(left: false).fill(Color(hex: "#151515")))
            if let timing { timing }
            HStack(alignment: .top, spacing: 10) {
                Text([info.giver, info.placeName].compactMap { $0 }.joined(separator: " · "))
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let reward = info.reward {
                    Text(reward).multilineTextAlignment(.trailing).frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
            .font(RB.font(13, "Medium")).foregroundStyle(RB.dim)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            ForEach(info.objectives) { o in step(o) }
            if info.objectives.count > 1 {
                let done = info.objectives.filter { info.ticked($0.id) }.count
                HStack(spacing: 5) {
                    ForEach(info.objectives) { o in
                        Circle().fill(info.ticked(o.id) ? Color(hex: "#098E09") : .clear)
                            .overlay(Circle().strokeBorder(info.ticked(o.id) ? Color(hex: "#098E09") : RB.dim, lineWidth: 1))
                            .frame(width: 8, height: 8)
                    }
                    Text("\(done) of \(info.objectives.count) steps").font(RB.font(13, "Medium")).foregroundStyle(RB.ink)
                        .padding(.leading, 6)
                }
                .accessibilityElement(children: .combine)
            }
            if !info.otherFacts.isEmpty || info.limit != nil {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(info.otherFacts) { f in factRow(f.label, f.value) }
                    if let limit = info.limit { factRow("Days", limit) }
                }
                .padding(.top, 4)
            }
            if let note = info.note {
                Text(note).font(RB.font(13)).foregroundStyle(Color(hex: "#86333B")).fixedSize(horizontal: false, vertical: true)
            }
            MenuHours(info: info)
            if let warning = info.warning { PointOfNoReturn(text: warning) }
            actions.padding(.top, 2)
        }
        .padding(10)
        .background(Rectangle().fill(Color.white.opacity(0.86)))
        .overlay(Rectangle().strokeBorder(Color(hex: "#C6CAD1"), lineWidth: 1))
        .padding(.leading, 18)
    }

    /// A label and its value on one row, the labels in one column.
    private func factRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(label).font(RB.font(12)).foregroundStyle(RB.dim).frame(width: 66, alignment: .leading)
            Text(value).font(RB.font(14, "Medium")).foregroundStyle(RB.ink).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    /// One step: a small tile, what to do (and where and when), and Done, Next or Later.
    private func step(_ o: MenuInfo.Objective) -> some View {
        let done = info.ticked(o.id)
        let next = info.current(o.id)
        return HStack(alignment: .center, spacing: 10) {
            ZStack {
                LinearGradient(colors: RB.thumb(info.entry.kind).colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                Text("\(o.id + 1)").font(RB.font(15, "Bold")).foregroundStyle(.white)
            }
            .frame(width: 56, height: 40)
            .overlay(Rectangle().strokeBorder(Color(hex: "#C6CAD1"), lineWidth: 1))
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(o.text).font(RB.font(15, "Medium")).foregroundStyle(RB.ink).fixedSize(horizontal: false, vertical: true)
                if let place = o.place { Text(place).font(RB.font(12)).foregroundStyle(RB.dim) }
                if let hours = o.hours { HoursLine(hours: hours, time: info.time) }
                if let missable = o.missable { Text(missable).font(RB.font(12)).foregroundStyle(Color(hex: "#86333B")) }
            }
            Spacer(minLength: 0)
            Text(done ? "Done" : next ? "Next" : "Later").font(RB.font(12, "DemiBold"))
                .foregroundStyle(done || next ? .white : RB.dim)
                .padding(.horizontal, 9).padding(.vertical, 3)
                .background(Capsule().fill(done ? Color(hex: "#176703") : next ? RB.chip : Color(hex: "#DCDEE1")))
                .fixedSize()
        }
        .padding(.vertical, 5)
        .overlay(alignment: .bottom) { Rectangle().fill(Color(hex: "#D5D8DC")).frame(height: 1) }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("menu-objective-\(o.id + 1)")
    }
}
