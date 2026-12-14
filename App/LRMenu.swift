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
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(pack.platform.uppercased()).font(LR.wide(10, .bold)).tracking(1.5).foregroundStyle(LR.dim)
                    Text(pack.title.uppercased()).font(LR.wide(19)).tracking(1).foregroundStyle(.white)
                        .lineLimit(3).minimumScaleFactor(0.7)
                        .accessibilityIdentifier("pack-title")
                }
                Spacer(minLength: 8)
                if pack.has("clock"), !progress.isEmpty { hud(pack) }
            }
            KinkRail().stroke(LR.silver.opacity(0.7), lineWidth: 1).frame(height: 6).accessibilityHidden(true)
        }
    }

    /// The doomsday clock: Day plate, days left on bronze, and the ring clock. Tap it to change the day or time.
    private func hud(_ pack: Pack) -> some View {
        let last = pack.clock?.extraDay ?? pack.clock?.maxDays ?? 13
        let maxDays = pack.clock?.maxDays ?? last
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
            HStack(spacing: 8) {
                VStack(alignment: .trailing, spacing: 3) {
                    Text("Day \(progress.day)").font(.custom("AvenirNext-HeavyItalic", size: 20))
                        .foregroundStyle(Color(hex: "#ECE0C9"))
                        .padding(.horizontal, 10).padding(.vertical, 2)
                        .background(SlantBar().fill(Color.black.opacity(0.7))
                            .overlay(alignment: .top) { Rectangle().fill(Color(hex: "#EBE894")).frame(height: 1.5) })
                    Text("\(max(maxDays - progress.day, 0)) Days Left").font(.custom("AvenirNext-BoldItalic", size: 12))
                        .foregroundStyle(Color(hex: "#F0E8D4"))
                        .padding(.horizontal, 8).padding(.vertical, 2)
                        .background(LinearGradient(colors: [Color(hex: "#40301C"), Color(hex: "#7A613D")],
                                                   startPoint: .leading, endPoint: .trailing))
                }
                ZStack {
                    Circle().fill(Color(hex: "#2B2924"))
                    Circle().strokeBorder(Color(hex: "#D4D0C3"), lineWidth: 3)
                    Circle().trim(from: 0, to: dayFraction).stroke(LR.teal, style: StrokeStyle(lineWidth: 3))
                        .rotationEffect(.degrees(-90)).padding(6)
                    Text(progress.time ?? "--:--").font(.custom("AvenirNext-DemiBold", size: 13)).monospacedDigit()
                        .foregroundStyle(.white)
                }
                .frame(width: 64, height: 64)
            }
            .contentShape(Rectangle())
        }
        .accessibilityLabel("Day \(progress.day) of \(maxDays)\(progress.time.map { ", about \($0)" } ?? ""). Change the day or time")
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

struct LRTabs: View {
    let tabs: [MenuTab]
    let selection: String
    let pick: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("QUESTS").font(LR.wide(22)).tracking(2).foregroundStyle(.white).accessibilityAddTraits(.isHeader)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(tabs) { t in
                        let on = t.id == selection
                        Button { Feedback.tap(); pick(t.id) } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(t.title.uppercased()).font(LR.wide(12, on ? .heavy : .semibold)).tracking(0.8)
                                    .foregroundStyle(on ? .white : LR.dim)
                                KinkRail(at: 0.7).stroke(on ? LR.teal : LR.silver.opacity(0.25), lineWidth: on ? 2 : 1)
                                    .frame(height: 4)
                            }
                            .padding(.horizontal, 8).frame(minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PressStyle())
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
        VStack(spacing: 3) {
            HStack {
                Text(story ? "MAIN QUESTS" : "QUESTS").frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 30)
                Text("RANK").frame(width: 50)
                Text("LIMIT").frame(width: 52)
            }
            .font(LR.wide(10, .bold)).tracking(1).foregroundStyle(LR.dim)
            Rectangle().fill(LR.silver.opacity(0.5)).frame(height: 1)
        }
        .accessibilityHidden(true)
    }
}

struct LRGroupHeader: View {
    let title: String
    let done: Int
    let total: Int

    var body: some View {
        HStack {
            Text(title.uppercased()).font(LR.wide(11, .heavy)).tracking(1).foregroundStyle(LR.teal)
            Spacer()
            Text("\(done)/\(total)").font(.custom("AvenirNext-DemiBold", size: 12)).foregroundStyle(LR.dim)
        }
        .padding(.top, 10)
        .accessibilityElement(children: .combine)
    }
}

/// One quest as a black bar fading out to a slant: the white hand on the picked one, rank stars and the day limit.
struct LRRow: View {
    let entry: LogEntry
    let selected: Bool
    let stars: Int?
    let days: DayRange?
    @State private var sway = false

    var body: some View {
        let faded = entry.state == .done || entry.state == .later
        HStack(spacing: 6) {
            Image(systemName: "hand.point.right.fill").font(.system(size: 16)).foregroundStyle(Color(hex: "#FFFBFC"))
                .offset(x: sway ? 3 : 0).opacity(selected ? 1 : 0).frame(width: 24)
                .onAppear { withAnimation(.easeInOut(duration: 0.6).repeatForever()) { sway = true } }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.title.uppercased()).font(LR.wide(12.5, .semibold))
                    .foregroundStyle(selected ? .white : (faded ? LR.dim : LR.row))
                    .multilineTextAlignment(.leading).lineLimit(2)
                tag
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(rank).font(.system(size: 11)).foregroundStyle(Color(hex: "#D2D9E1")).frame(width: 50)
                .accessibilityLabel(stars.map { "Rank \($0)" } ?? "")
            Text(limit).font(.custom("AvenirNext-DemiBold", size: 12)).foregroundStyle(LR.row).frame(width: 52)
        }
        .padding(.vertical, 6)
        .frame(minHeight: 44)
        .background(alignment: .leading) {
            SlantBar().fill(LinearGradient(colors: [.black.opacity(selected ? 0.95 : 0.75), .black.opacity(0)],
                                           startPoint: .leading, endPoint: .trailing))
                .padding(.vertical, 3)
        }
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var tag: some View {
        switch entry.state {
        case .started:
            Text("ACTIVE").font(LR.wide(9, .heavy)).tracking(1).foregroundStyle(LR.teal)
        case .done:
            Text("CLEARED").font(LR.wide(9, .heavy)).tracking(1).foregroundStyle(.black)
                .padding(.horizontal, 6).padding(.vertical, 1).background(LR.silver)
        case .later:
            Text("LOCKED").font(LR.wide(9, .heavy)).tracking(1).foregroundStyle(LR.dim)
        case .open:
            if entry.missable != nil {
                Text("MISSABLE").font(LR.wide(9, .heavy)).tracking(1).foregroundStyle(Color(hex: "#E8A0AE"))
            }
        }
    }

    private var rank: String {
        guard let s = stars, s > 0 else { return "" }
        let n = min(s, 3)
        return String(repeating: "★", count: n) + String(repeating: "☆", count: 3 - n)
    }

    private var limit: String {
        switch (days?.from, days?.to) {
        case let (a?, b?): return "\(a)–\(b)"
        case let (a?, nil): return "\(a)–"
        case let (nil, b?): return "–\(b)"
        default: return "———"
        }
    }
}

/// The HELP bar at the top of Lightning Returns' menus, here saying what he did last.
struct LRHelpBar: View {
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Text("HELP").font(LR.wide(10, .heavy)).tracking(1).foregroundStyle(.black)
                .padding(.horizontal, 6).padding(.vertical, 2).background(LR.silver)
            Text("Previously: \(text)").font(.custom("AvenirNext-MediumItalic", size: 14)).foregroundStyle(LR.row)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(Color.black.opacity(0.6))
        .overlay(alignment: .bottom) { Rectangle().fill(LR.silver.opacity(0.5)).frame(height: 1) }
        .accessibilityElement(children: .combine)
    }
}
