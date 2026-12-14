import SwiftUI

// Lightning Returns' own menus (refs/STYLE.md): a navy checkerboard, no boxes, thin silver rails that kink
// at 45 degrees, black bars that fade out with a slanted end, wide italic capitals, a white gloved hand on
// the picked quest, and the doomsday clock's Day plate and ring clock at the top right.

enum LR {
    static let silver = Color(hex: "#D9D9D4")
    static let row = Color(hex: "#E4E1E0")
    static let dim = Color(hex: "#A9B4BE")
    static let teal = Color(hex: "#ACE4E1")
    static let edge = Color(hex: "#888592")
    static func wide(_ size: CGFloat, _ weight: Font.Weight = .heavy) -> Font {
        .system(size: size, weight: weight).width(.expanded).italic()
    }
}

/// A silver rail with a 45 degree kink, like the frames of Lightning Returns' menus.
struct KinkRail: Shape {
    var at: CGFloat = 0.62
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: r.minX, y: r.minY))
            p.addLine(to: CGPoint(x: r.width * at, y: r.minY))
            p.addLine(to: CGPoint(x: r.width * at + r.height, y: r.maxY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        }
    }
}

struct LRHeader: View {
    @EnvironmentObject var model: AppModel
    let loaded: LoadedPack
    let progress: GameProgress

    var body: some View {
        let pack = loaded.pack
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 3) {
                Text(pack.platform.uppercased()).font(LR.wide(9, .bold)).tracking(1.5).foregroundStyle(LR.dim)
                Text(pack.title).font(.custom("AvenirNext-MediumItalic", size: 17)).foregroundStyle(.white)
                    .lineLimit(2).minimumScaleFactor(0.7)
                    .accessibilityIdentifier("pack-title")
            }
            Spacer(minLength: 8)
            if pack.has("clock"), !progress.isEmpty { hud(pack) }
        }
    }

    /// The doomsday clock: the Day plate, days left, and the ring clock. Tap it to change the day or time.
    private func hud(_ pack: Pack) -> some View {
        let last = pack.clock?.extraDay ?? pack.clock?.maxDays ?? 13
        let maxDays = pack.clock?.maxDays ?? last
        let left = max(maxDays - progress.day, 0)
        return Menu {
            Section("Day") {
                ForEach(1...last, id: \.self) { d in
                    Button(d == progress.day ? "Day \(d) (now)" : "Day \(d)") { setDay(d) }
                }
            }
            Section("Time") {
                Button("I don't know") { setTime(nil) }
                ForEach(0..<24, id: \.self) { h in Button(String(format: "%02d:00", h)) { setTime(String(format: "%02d:00", h)) } }
            }
        } label: {
            HStack(spacing: 10) {
                VStack(alignment: .trailing, spacing: 0) {
                    Text("Day \(progress.day)").font(.custom("AvenirNext-Medium", size: 28)).foregroundStyle(Color(hex: "#F2EEE6"))
                    Text(String(format: "%02d Days Left", left)).font(.custom("AvenirNext-Medium", size: 13)).tracking(0.5)
                        .foregroundStyle(Color(hex: "#D6C49A"))
                }
                ZStack {
                    Circle().fill(Color(hex: "#0E141B"))
                    Circle().strokeBorder(Color(hex: "#D4D0C3"), lineWidth: 2)
                    Circle().trim(from: 0, to: dayFraction).stroke(LR.teal.opacity(0.8), style: StrokeStyle(lineWidth: 2))
                        .rotationEffect(.degrees(-90)).padding(5)
                    Capsule().fill(Color(hex: "#E0B85A")).frame(width: 2, height: 16).offset(y: -8)
                        .rotationEffect(.degrees(Double(dayFraction) * 360))
                    Text(progress.time ?? "SET").font(.custom("AvenirNext-DemiBold", size: 13)).monospacedDigit()
                        .foregroundStyle(.white)
                        .padding(.horizontal, 3).background(Color(hex: "#0E141B").opacity(0.8))
                }
                .frame(width: 60, height: 60)
            }
            .contentShape(Rectangle())
        }
        .accessibilityLabel("Day \(progress.day) of \(maxDays), \(left) days left\(progress.time.map { ", about \($0)" } ?? ""). Change the day or time")
        .accessibilityIdentifier("doomsday-clock")
    }

    private var dayFraction: CGFloat {
        guard let t = progress.time, let h = Double(t.prefix(2)) else { return 0 }
        let start = 6.0   // the in-game day turns over at 6:00
        return CGFloat(((h - start + 24).truncatingRemainder(dividingBy: 24)) / 24)
    }

    private func setDay(_ d: Int) { Feedback.tap(); model.update(loaded.pack.id) { $0.day = d } }
    private func setTime(_ t: String?) { Feedback.tap(); model.update(loaded.pack.id) { $0.time = t } }
}

/// The HELP line, the menu's name at the right, then the tabs in thin wide italics, the one picked underlined.
struct LRTabs: View {
    let tabs: [MenuTab]
    let selection: String
    let pick: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                HStack(spacing: 3) {
                    Rectangle().fill(LR.silver).frame(width: 12, height: 1).rotationEffect(.degrees(-30))
                    Text("HELP").font(LR.wide(10, .regular)).tracking(1).foregroundStyle(LR.dim)
                }
                Text("Pick a quest to see where it is.").font(.custom("AvenirNext-Regular", size: 15)).foregroundStyle(LR.row)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            Rectangle().fill(LR.silver.opacity(0.6)).frame(height: 1).padding(.horizontal, -14)
            HStack {
                Spacer()
                Text("Quests").font(.custom("AvenirNext-Medium", size: 15)).foregroundStyle(.white)
                    .overlay(alignment: .bottom) { Rectangle().fill(.white).frame(height: 1).offset(y: 3) }
                    .accessibilityAddTraits(.isHeader)
            }
            .padding(.top, 4)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(tabs) { t in
                        let on = t.id == selection
                        Button { Feedback.tap(); pick(t.id) } label: {
                            Text(MenuTab.short(t.title).uppercased()).font(LR.wide(12, on ? .medium : .regular)).tracking(1)
                                .foregroundStyle(on ? .white : LR.dim)
                                .padding(.horizontal, 8).padding(.vertical, 6)
                                .overlay(alignment: .bottom) {
                                    Rectangle().fill(on ? Color.white : .clear).frame(height: 1.5)
                                }
                                .frame(minHeight: 44)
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
    }
}

struct LRColumns: View {
    let story: Bool

    var body: some View {
        HStack {
            Text("QUESTS").frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 30)
            Text("RANK").frame(width: LRRow.rankWidth)
            Text("HOURS").frame(width: LRRow.hoursWidth)
        }
        .font(LR.wide(10, .regular)).tracking(1).foregroundStyle(LR.dim)
        .padding(.top, 2)
        .accessibilityHidden(true)
    }
}

/// The region's name in a big light italic, with the tab and how many are done beside it.
struct LRGroupHeader: View {
    let title: String
    let kind: String
    let done: Int
    let total: Int

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(title).font(.custom("AvenirNext-Italic", size: 23)).foregroundStyle(.white)
                .lineLimit(2).minimumScaleFactor(0.8)
            Text("\(kind) · \(done) of \(total) done").font(.custom("AvenirNext-Regular", size: 13)).foregroundStyle(LR.dim)
                .lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: 0)
        }
        .padding(.top, 10).padding(.bottom, 2)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// One quest as a dark band under a thin rule: the white hand on the picked one (whose band goes light),
/// the title with its NEW or DONE tag, rank stars and the giver's hours.
struct LRRow: View {
    static let rankWidth: CGFloat = 50
    static let hoursWidth: CGFloat = 90
    let entry: LogEntry
    let selected: Bool
    let isNew: Bool
    let stars: Int?
    let hours: String
    let days: DayRange?
    var timing: AnyView? = nil
    @State private var sway = false

    var body: some View {
        let faded = entry.state == .done || entry.state == .later
        HStack(spacing: 6) {
            Image(systemName: "hand.point.right.fill").font(.system(size: 17)).foregroundStyle(Color(hex: "#FFFBFC"))
                .offset(x: sway ? 3 : 0).opacity(selected ? 1 : 0).frame(width: 24)
                .onAppear { withAnimation(.easeInOut(duration: 0.6).repeatForever()) { sway = true } }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(entry.title).font(.custom("AvenirNext-Medium", size: 16))
                        .foregroundStyle(faded ? LR.dim : .white)
                        .multilineTextAlignment(.leading).lineLimit(2)
                    badge
                }
                subline
                if let timing { timing }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(rank).font(.system(size: 13)).foregroundStyle(faded ? LR.dim : Color(hex: "#E8E6E0"))
                .frame(width: Self.rankWidth)
                .accessibilityLabel(stars.map { "Rank \($0) of 3" } ?? "")
            Text(hours).font(.custom("AvenirNext-Regular", size: 13)).monospacedDigit()
                .foregroundStyle(faded ? LR.dim : LR.row).lineLimit(1).minimumScaleFactor(0.75)
                .frame(width: Self.hoursWidth)
        }
        .padding(.vertical, 9)
        .frame(minHeight: 50)
        .background {
            // The band runs to the screen's edges, as the game's rows do.
            Group {
                if selected {
                    LinearGradient(colors: [.white.opacity(0.24), .white.opacity(0.08)], startPoint: .leading, endPoint: .trailing)
                } else {
                    Color.black.opacity(0.55)
                }
            }
            .overlay(alignment: .bottom) { Rectangle().fill(LR.silver.opacity(0.3)).frame(height: 1) }
            .padding(.horizontal, -14)
        }
        .contentShape(Rectangle())
    }

    /// NEW on an olive plate for a quest he hasn't opened; DONE in an outline once it's cleared.
    @ViewBuilder
    private var badge: some View {
        if entry.state == .done {
            Text("DONE").font(LR.wide(8.5, .medium)).tracking(1).foregroundStyle(LR.dim)
                .padding(.horizontal, 5).padding(.vertical, 2)
                .overlay(Rectangle().strokeBorder(LR.dim, lineWidth: 1))
                .fixedSize()
        } else if isNew {
            Text("NEW").font(LR.wide(8.5, .semibold)).tracking(1).foregroundStyle(Color(hex: "#EEEBC2"))
                .padding(.horizontal, 5).padding(.vertical, 2)
                .background(Color(hex: "#5C5B1F"))
                .fixedSize()
        }
    }

    /// The small line under the title: under way, locked, missable, or the days it runs.
    @ViewBuilder
    private var subline: some View {
        switch entry.state {
        case .started:
            Text("ACTIVE").font(LR.wide(9, .heavy)).tracking(1).foregroundStyle(LR.teal)
        case .later:
            Text("LOCKED").font(LR.wide(9, .heavy)).tracking(1).foregroundStyle(LR.dim)
        case .done:
            EmptyView()
        case .open:
            if entry.missable != nil {
                Text("MISSABLE" + (dayText.map { " · " + $0 } ?? "")).font(LR.wide(9, .heavy)).tracking(1)
                    .foregroundStyle(Color(hex: "#E8A0AE"))
            } else if let text = dayText {
                Text(text).font(LR.wide(9, .bold)).tracking(1).foregroundStyle(LR.dim)
            }
        }
    }

    private var dayText: String? {
        guard let days else { return nil }
        switch (days.from, days.to) {
        case let (a?, b?): return "DAY \(a)–\(b)"
        case let (a?, nil): return "FROM DAY \(a)"
        case let (nil, b?): return "UNTIL DAY \(b)"
        default: return nil
        }
    }

    private var rank: String {
        guard let s = stars, s > 0 else { return "" }
        let n = min(s, 3)
        return String(repeating: "★", count: n) + String(repeating: "☆", count: 3 - n)
    }
}
