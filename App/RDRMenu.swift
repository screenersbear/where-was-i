import SwiftUI

// Red Dead Redemption 2's own menus (refs/STYLE.md): grainy near-black, "CHAPTER" in white condensed
// capitals on a thin rule, sepia progress tiles with torn edges and a red frame on the one you're in,
// grey mission bars with a medal on the right and a deep red outline on the picked one, a checklist of
// square boxes with red ticks, and the journal's handwriting on paper.

enum RD {
    static let white = Color(hex: "#F0F0F0")
    static let dim = Color(hex: "#B5B2AE")
    static let bar = Color(hex: "#363536")
    static let rule = Color(hex: "#C0C0C0").opacity(0.7)
    static let sepia = [Color(hex: "#4A3A2A"), Color(hex: "#8B7355")]
    static func cond(_ size: CGFloat, _ weight: String = "DemiBold") -> Font { .custom("AvenirNextCondensed-\(weight)", size: size) }
    static func title(_ size: CGFloat) -> Font { .custom("Futura-CondensedExtraBold", size: size) }
}

/// A rough bottom edge, like a torn photograph.
struct TornEdge: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: r.minX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
            var x = r.maxX
            var up = false
            while x > r.minX {
                p.addLine(to: CGPoint(x: x, y: r.maxY - (up ? 4 : 0)))
                x -= 7
                up.toggle()
            }
            p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
            p.closeSubpath()
        }
    }
}

/// A sepia picture block with the journal's ruled lines, standing in for the game's mission photographs.
struct SepiaPlate: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: RD.sepia, startPoint: .topLeading, endPoint: .bottomTrailing)
            MotifShape(kind: "journal").stroke(Color(hex: "#E8D9B8").opacity(0.18), lineWidth: 1)
            LinearGradient(colors: [.clear, .black.opacity(0.65)], startPoint: .center, endPoint: .bottom)
        }
        .accessibilityHidden(true)
    }
}

struct RDRHeader: View {
    let loaded: LoadedPack
    let progress: GameProgress

    var body: some View {
        let pack = loaded.pack
        let chapter = progress.isEmpty ? nil : Engine(pack: pack).currentChapter(progress)
        VStack(alignment: .leading, spacing: 4) {
            Text("\(pack.title) · \(pack.platform)".uppercased()).font(RD.cond(12)).tracking(1.2).foregroundStyle(RD.dim)
                .accessibilityIdentifier("pack-title")
            if let chapter {
                Text(pack.chapterName(chapter).uppercased()).font(RD.title(34)).foregroundStyle(.white)
                    .accessibilityAddTraits(.isHeader).opensChapterSwitch(loaded, tint: RD.dim)
                Rectangle().fill(RD.rule).frame(height: 1)
                if let title = pack.chapter(chapter)?.title {
                    Text(title.uppercased()).font(RD.cond(15, "Medium")).tracking(1).foregroundStyle(RD.dim)
                }
            } else {
                Rectangle().fill(RD.rule).frame(height: 1)
            }
        }
    }
}

/// The log's tabs as the game's progress tiles: a torn sepia picture, the name and how many are done.
struct RDRTiles: View {
    let tabs: [MenuTab]
    let selection: String
    let pick: (String) -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 8)], spacing: 8) {
            ForEach(tabs) { t in
                let on = t.id == selection
                Button { Feedback.tap(); pick(t.id) } label: {
                    ZStack(alignment: .bottom) {
                        SepiaPlate().clipShape(TornEdge())
                        HStack(alignment: .lastTextBaseline) {
                            Text(t.title.uppercased()).font(RD.cond(13, "Bold")).foregroundStyle(.white)
                                .lineLimit(2).minimumScaleFactor(0.8).multilineTextAlignment(.leading)
                            Spacer(minLength: 2)
                            Text("\(t.count.done)/\(t.count.total)").font(RD.cond(13)).foregroundStyle(.white)
                        }
                        .padding(.horizontal, 7).padding(.bottom, 8)
                    }
                    .frame(height: 62)
                    .overlay(Rectangle().strokeBorder(on ? Color(hex: "#A92E34") : .white.opacity(0.15), lineWidth: on ? 3 : 1))
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("\(t.title), \(t.count.done) of \(t.count.total) done")
                .accessibilityIdentifier("log-tab-\(t.id)")
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}

struct RDRGroupHeader: View {
    let title: String
    let done: Int
    let total: Int

    var body: some View {
        VStack(spacing: 4) {
            HStack(alignment: .lastTextBaseline) {
                Text(title.uppercased()).font(RD.cond(15, "Bold")).tracking(0.8).foregroundStyle(RD.white)
                Spacer()
                Text("\(done)/\(total)").font(RD.cond(14)).foregroundStyle(RD.dim)
            }
            Rectangle().fill(RD.rule).frame(height: 1)
        }
        .padding(.top, 12)
        .accessibilityElement(children: .combine)
    }
}

/// A mission bar: grey, white condensed title, a medal on the right, a red outline when picked.
struct RDRRow: View {
    let entry: LogEntry
    let selected: Bool

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(entry.title).font(RD.cond(17)).foregroundStyle(entry.state == .done || entry.state == .later ? RD.dim : RD.white)
                    .multilineTextAlignment(.leading).lineLimit(2)
                switch entry.state {
                case .started: Text("ACTIVE").font(RD.cond(11, "Bold")).tracking(1).foregroundStyle(.white)
                case .later: Text("LOCKED").font(RD.cond(11, "Bold")).tracking(1).foregroundStyle(RD.dim)
                case .open:
                    if entry.missable != nil { Text("MISSABLE").font(RD.cond(11, "Bold")).tracking(1).foregroundStyle(RD.dim) }
                case .done: EmptyView()
                }
                TimingTag(timing: entry.timing)
            }
            Spacer(minLength: 4)
            medal.frame(width: 26, height: 26).accessibilityHidden(true)
        }
        .padding(.horizontal, 12).padding(.vertical, 6)
        .frame(minHeight: 44)
        .background(RD.bar)
        .overlay(Rectangle().strokeBorder(selected ? Look.rdrRed : .clear, lineWidth: 2.5))
        .padding(.vertical, 1)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var medal: some View {
        switch entry.state {
        case .done:
            ZStack {
                Circle().fill(Color(hex: "#CCA56A"))
                Circle().strokeBorder(Color(hex: "#FAE1B2"), lineWidth: 2)
                Image(systemName: "checkmark").font(.system(size: 11, weight: .heavy)).foregroundStyle(Color(hex: "#3A2A12"))
            }
        case .started:
            ZStack {
                Circle().strokeBorder(Look.rdrRed, lineWidth: 2)
                Image(systemName: "star.fill").font(.system(size: 11)).foregroundStyle(Color(hex: "#E0605A"))
            }
        case .later:
            Image(systemName: "lock.fill").font(.system(size: 13)).foregroundStyle(RD.dim)
        case .open:
            Circle().strokeBorder(Color(hex: "#C0C0C0").opacity(0.6), lineWidth: 1.5)
        }
    }
}

/// The journal: what he did last, handwritten on paper.
struct RDRJournal: View {
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Journal").font(.custom("SnellRoundhand-Black", size: 22)).foregroundStyle(Color(hex: "#2E332D"))
            Text(text).font(.custom("SnellRoundhand-Bold", size: 20)).foregroundStyle(Color(hex: "#2E332D"))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LinearGradient(colors: [Color(hex: "#B6AD90"), Color(hex: "#C2BA9E")], startPoint: .top, endPoint: .bottom))
        .overlay(Rectangle().strokeBorder(Color(hex: "#6E6650").opacity(0.6), lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}

/// The picked mission: its picture, title, the facts and a checklist with square boxes and red ticks,
/// inside the double-line frame of the game's side panels.
struct RDRInfoPanel<Actions: View>: View {
    let info: MenuInfo
    let actions: Actions

    init(info: MenuInfo, @ViewBuilder actions: () -> Actions) {
        self.info = info
        self.actions = actions()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack(alignment: .bottomLeading) {
                SepiaPlate().clipShape(TornEdge())
                VStack(alignment: .leading, spacing: 2) {
                    Text(info.kindLabel.uppercased()).font(RD.cond(12, "Bold")).tracking(1).foregroundStyle(RD.white)
                    Text(info.entry.title.uppercased()).font(RD.title(24)).foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(10).padding(.bottom, 4)
            }
            .frame(minHeight: 96)
            ForEach(info.facts) { f in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(f.label.uppercased()).font(RD.cond(12, "Bold")).tracking(0.8).foregroundStyle(RD.dim)
                        .frame(width: 70, alignment: .leading)
                    Text(f.value).font(RD.cond(16, "Medium")).foregroundStyle(RD.white).fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
            if let note = info.note {
                Text(note).font(RD.cond(15)).foregroundStyle(Color(hex: "#E0605A")).fixedSize(horizontal: false, vertical: true)
            }
            MenuHours(info: info)
            if let warning = info.warning { PointOfNoReturn(text: warning) }
            if !info.objectives.isEmpty {
                Text("CHECKLIST").font(RD.cond(13, "Bold")).tracking(1.2).foregroundStyle(RD.dim).padding(.top, 2)
                ForEach(info.objectives) { o in item(o) }
            }
            actions.padding(.top, 4)
        }
        .padding(12)
        .background(Color(hex: "#191512"))
        .overlay(Rectangle().strokeBorder(RD.rule, lineWidth: 1).padding(3))
        .overlay(Rectangle().strokeBorder(RD.rule.opacity(0.5), lineWidth: 1).padding(6))
        .padding(.vertical, 4)
    }

    private func item(_ o: MenuInfo.Objective) -> some View {
        HStack(alignment: .top, spacing: 10) {
            ZStack {
                Rectangle().fill(info.ticked(o.id) ? Color.white : .clear)
                Rectangle().strokeBorder(Color(hex: "#DADADA"), lineWidth: 1.5)
                if info.ticked(o.id) {
                    Image(systemName: "checkmark").font(.system(size: 12, weight: .heavy)).foregroundStyle(Color(hex: "#822436"))
                }
            }
            .frame(width: 18, height: 18).padding(.top, 2)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(o.text).font(RD.cond(16, "Medium")).foregroundStyle(RD.white).fixedSize(horizontal: false, vertical: true)
                if let place = o.place { Text(place.uppercased()).font(RD.cond(12)).tracking(0.8).foregroundStyle(RD.dim) }
                if let hours = o.hours { HoursLine(hours: hours, time: info.time) }
                if let missable = o.missable { Text(missable).font(RD.cond(14)).foregroundStyle(Color(hex: "#E0605A")) }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("menu-objective-\(o.id + 1)")
    }
}
