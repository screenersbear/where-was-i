import SwiftUI

// Final Fantasy VII Rebirth's own menus (refs/STYLE.md): frosted light grey with a green wash at the left,
// a black angled tab bar whose active tab glows green, a green region band, quest cards with a number
// circle, royal-blue selection with a glow and a diamond cursor outside the card, green Complete and red
// "Available from Chapter" pills, and a detail panel under a black pill header with green objective pips.

enum RB {
    static let ink = Color(hex: "#191411")
    static let dim = Color(hex: "#45484D")
    static let blue = Color(hex: "#0B3693")
    static let glow = Color(hex: "#6B9CC5")
    static let pill = Color(hex: "#272727")
    static let frost = Color(hex: "#E2E3E3")
    static let panel = Color(hex: "#BEC2C6")
    static func font(_ size: CGFloat, _ weight: String = "DemiBold") -> Font { .custom("AvenirNext-\(weight)", size: size) }

    /// A stand-in for the game's small picture on each card, coloured by kind of entry.
    static func thumb(_ kind: String) -> (colors: [Color], icon: String) {
        switch kind {
        case "story": return ([Color(hex: "#1F3B63"), Color(hex: "#3E6E9E")], "book.fill")
        case "intel", "collectible", "challenge":
            return ([Color(hex: "#2E5266"), Color(hex: "#6096BB")], kind == "intel" ? "antenna.radiowaves.left.and.right" : "sparkles")
        case "minigame", "cards": return ([Color(hex: "#4A2E5C"), Color(hex: "#8A5FA8")], "gamecontroller.fill")
        default: return ([Color(hex: "#1D5532"), Color(hex: "#43844C")], "person.2.fill")
        }
    }
}

struct RebirthHeader: View {
    let loaded: LoadedPack
    let progress: GameProgress

    var body: some View {
        let pack = loaded.pack
        let chapter = Engine(pack: pack).currentChapter(progress)
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(pack.platform.uppercased()).font(RB.font(10, "Bold")).tracking(1.2).foregroundStyle(RB.dim)
                Text(pack.title).font(RB.font(22, "Bold")).foregroundStyle(RB.ink).lineLimit(2).minimumScaleFactor(0.7)
                    .accessibilityIdentifier("pack-title")
            }
            Spacer(minLength: 6)
            if let chapter, !progress.isEmpty {
                VStack(alignment: .trailing, spacing: 0) {
                    Text(pack.chapterName(chapter)).font(RB.font(15, "Bold")).foregroundStyle(.white)
                    if let title = pack.chapter(chapter)?.title {
                        Text(title).font(RB.font(11, "Medium")).foregroundStyle(.white).lineLimit(1)
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(AngledTab().fill(Color(hex: "#0870B3")))
                .opensChapterSwitch(loaded, tint: RB.ink)
            }
        }
    }
}

/// The black angled tab bar with its L2 and R2 ends; the tab you're on glows green.
struct RebirthTabs: View {
    let tabs: [MenuTab]
    let selection: String
    let pick: (String) -> Void

    var body: some View {
        HStack(spacing: 0) {
            chip("L2")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 2) {
                    ForEach(tabs) { t in
                        let on = t.id == selection
                        Button { Feedback.tap(); pick(t.id) } label: {
                            Text(t.title).font(RB.font(14, on ? "Bold" : "DemiBold"))
                                .foregroundStyle(on ? .white : Color(hex: "#9A9A9A"))
                                .padding(.horizontal, 12).frame(minHeight: 44)
                                .background {
                                    if on {
                                        // Intel and world entries glow gold, as the game's Intel menu does; quests glow green.
                                        let gold = t.id == "world" || t.id == "intel"
                                        let glow = gold ? Color(hex: "#E2B44C") : Look.rebirthGlow
                                        AngledTab().fill(LinearGradient(colors: gold ? [Color(hex: "#4A2E00"), Color(hex: "#6D4300")]
                                                                        : [Color(hex: "#053F02"), Color(hex: "#12570B")],
                                                                        startPoint: .top, endPoint: .bottom))
                                            .overlay(AngledTab().stroke(glow, lineWidth: 1.5))
                                            .shadow(color: glow.opacity(0.7), radius: 6)
                                            .padding(.vertical, 5)
                                    }
                                }
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(PressStyle())
                        .accessibilityIdentifier("log-tab-\(t.id)")
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 4)
            }
            chip("R2")
        }
        .background(AngledTab().fill(Color(hex: "#151515")))
    }

    private func chip(_ text: String) -> some View {
        Text(text).font(RB.font(10, "Bold")).foregroundStyle(.black)
            .padding(.horizontal, 5).padding(.vertical, 2)
            .background(RoundedRectangle(cornerRadius: 3).fill(Color(hex: "#D6D6D6")))
            .padding(.horizontal, 8)
            .accessibilityHidden(true)
    }
}

struct RebirthGroupHeader: View {
    let title: String
    let done: Int
    let total: Int

    var body: some View {
        HStack {
            Text(title).font(RB.font(14, "Bold")).foregroundStyle(RB.ink)
            Spacer()
            Text("\(done)/\(total) Cleared").font(RB.font(12)).foregroundStyle(.white)
                .padding(.horizontal, 8).padding(.vertical, 3).background(Capsule().fill(RB.pill))
        }
        .padding(.top, 10)
        .accessibilityElement(children: .combine)
    }
}

/// One quest card: a picture block, the number circle and title on a frosted strip, and its state pill.
struct RebirthCard: View {
    let entry: LogEntry
    let selected: Bool
    let number: Int
    let from: Int?

    var body: some View {
        let thumb = RB.thumb(entry.kind)
        HStack(spacing: 4) {
            Image(systemName: "diamond.fill").font(.system(size: 12)).foregroundStyle(Color(hex: "#89B0C9"))
                .opacity(selected ? 1 : 0).frame(width: 14).accessibilityHidden(true)
            HStack(spacing: 10) {
                ZStack {
                    LinearGradient(colors: thumb.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                    Image(systemName: thumb.icon).font(.system(size: 18)).foregroundStyle(.white.opacity(0.85))
                }
                .frame(width: 58, height: 50)
                .clipShape(RoundedRectangle(cornerRadius: 3))
                .saturation(entry.state == .later ? 0 : 1)
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 8) {
                        Text("\(number)").font(RB.font(12, "Bold")).foregroundStyle(selected ? RB.blue : .white)
                            .frame(width: 24, height: 24).background(Circle().fill(selected ? .white : Color(hex: "#585960")))
                        Text(entry.title).font(RB.font(15)).foregroundStyle(selected ? .white : RB.ink)
                            .multilineTextAlignment(.leading).lineLimit(2)
                    }
                    pill
                    TimingTag(timing: entry.timing, besidePill: from != nil)
                }
                Spacer(minLength: 0)
            }
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 4).fill(selected ? RB.blue : RB.frost.opacity(entry.state == .later ? 0.6 : 0.95)))
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(selected ? RB.glow : Color(hex: "#C6CAD1"), lineWidth: selected ? 2 : 1))
            .shadow(color: selected ? RB.glow.opacity(0.8) : .clear, radius: 6)
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var pill: some View {
        switch entry.state {
        case .done:
            label("Complete", icon: "checkmark", fill: Color(hex: "#176703"), rim: Color(hex: "#8FDA55"))
        case .later:
            label(from.map { "Available from Chapter \($0)" } ?? (entry.needs ?? "Not yet"), icon: "lock.fill",
                  fill: Color(hex: "#98464D"), rim: Color(hex: "#C77A80"))
        case .started:
            label("In progress", icon: "flag.fill", fill: selected ? .white : RB.blue, rim: RB.glow,
                  ink: selected ? RB.blue : .white)
        case .open:
            if let m = entry.missable {
                Text("Missable · \(m)").font(RB.font(11)).foregroundStyle(selected ? .white : Color(hex: "#86333B")).lineLimit(1)
            }
        }
    }

    private func label(_ text: String, icon: String, fill: Color, rim: Color, ink: Color = .white) -> some View {
        Label(text, systemImage: icon).font(RB.font(11, "Bold")).foregroundStyle(ink).lineLimit(1)
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(Capsule().fill(fill)).overlay(Capsule().strokeBorder(rim, lineWidth: 1))
    }
}

/// What he did last, on a frosted strip with a blue edge.
struct RebirthHint: View {
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Rectangle().fill(RB.blue).frame(width: 3)
            VStack(alignment: .leading, spacing: 3) {
                Text("PREVIOUSLY").font(RB.font(10, "Bold")).tracking(1.2).foregroundStyle(RB.dim)
                Text(text).font(RB.font(14, "Medium")).foregroundStyle(RB.ink).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 4).fill(RB.frost.opacity(0.9)))
        .accessibilityElement(children: .combine)
    }
}

/// The detail panel: a black pill header, green pips for the objectives, objective cards and the quest's facts.
struct RebirthInfoPanel<Actions: View>: View {
    let info: MenuInfo
    let actions: Actions

    init(info: MenuInfo, @ViewBuilder actions: () -> Actions) {
        self.info = info
        self.actions = actions()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Text("\(info.number)").font(RB.font(13, "Bold")).foregroundStyle(.white)
                    .frame(width: 26, height: 26).background(Circle().fill(Color(hex: "#585960")))
                Text(info.entry.title).font(RB.font(16, "Bold")).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10).padding(.vertical, 8)
            .background(Capsule().fill(RB.pill))
            Text(info.kindLabel).font(RB.font(12, "Bold")).foregroundStyle(RB.dim)
            if !info.objectives.isEmpty {
                if info.objectives.count > 1 {
                    HStack(spacing: 5) {
                        ForEach(info.objectives) { o in
                            Circle().fill(info.current(o.id) ? Color.black : (info.ticked(o.id) ? Color(hex: "#098E09") : Color(hex: "#C0E1C0")))
                                .frame(width: 9, height: 9)
                        }
                    }
                    .accessibilityHidden(true)
                }
                ForEach(info.objectives) { o in objective(o) }
            }
            if !info.facts.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(info.facts) { f in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text(f.label).font(RB.font(12)).foregroundStyle(RB.dim).frame(width: 66, alignment: .leading)
                            Text(f.value).font(RB.font(14, "Medium")).foregroundStyle(RB.ink).fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityElement(children: .combine)
                    }
                    if let limit = info.limit { Text(limit).font(RB.font(13)).foregroundStyle(RB.ink) }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 4).fill(RB.panel))
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Color(hex: "#C6CAD1"), lineWidth: 1))
            }
            if let note = info.note {
                Text(note).font(RB.font(13)).foregroundStyle(Color(hex: "#86333B")).fixedSize(horizontal: false, vertical: true)
            }
            MenuHours(info: info)
            if let warning = info.warning { PointOfNoReturn(text: warning) }
            actions
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 6).fill(RB.frost.opacity(0.55)))
        .padding(.leading, 18)
    }

    private func objective(_ o: MenuInfo.Objective) -> some View {
        HStack(alignment: .top, spacing: 10) {
            ZStack {
                LinearGradient(colors: RB.thumb(info.entry.kind).colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                Text("\(o.id + 1)").font(RB.font(15, "Bold")).foregroundStyle(.white)
            }
            .frame(width: 40, height: 40).clipShape(RoundedRectangle(cornerRadius: 3))
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(o.text).font(RB.font(14, "Medium")).foregroundStyle(RB.ink).fixedSize(horizontal: false, vertical: true)
                if let place = o.place { Text(place).font(RB.font(12)).foregroundStyle(RB.dim) }
                if let hours = o.hours { HoursLine(hours: hours, time: info.time) }
                if let missable = o.missable { Text(missable).font(RB.font(12)).foregroundStyle(Color(hex: "#86333B")) }
            }
            Spacer(minLength: 0)
            if info.ticked(o.id) {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Color(hex: "#176703"))
            }
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 4).fill(Color.white.opacity(0.75)))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("menu-objective-\(o.id + 1)")
    }
}
