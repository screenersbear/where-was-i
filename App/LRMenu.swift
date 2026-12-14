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

/// The top of Lightning Returns' quest menu, as on the board: the way back to the shelf at the left, the
/// book's name beside it, and the doomsday clock at the right (the Day plate, days left and the ring clock).
struct LRHeader: View {
    @EnvironmentObject var model: AppModel
    let loaded: LoadedPack
    let progress: GameProgress

    var body: some View {
        let pack = loaded.pack
        HStack(alignment: .center, spacing: 6) {
            Button { Feedback.tap(); model.backToShelf() } label: {
                Image(systemName: "chevron.left").font(.system(size: 21, weight: .regular)).foregroundStyle(LR.row)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
            .padding(.leading, -10)
            .accessibilityLabel("Back to the shelf")
            .accessibilityIdentifier("back-to-shelf")
            VStack(alignment: .leading, spacing: 3) {
                Text(pack.platform.uppercased()).font(LR.wide(9, .bold)).tracking(1.5).foregroundStyle(LR.dim)
                Text(pack.title).font(.custom("AvenirNext-MediumItalic", size: 15)).foregroundStyle(.white)
                    .lineLimit(2).minimumScaleFactor(0.7)
                    .accessibilityIdentifier("pack-title")
            }
            Spacer(minLength: 6)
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
                        .lineLimit(1).fixedSize()
                    Text(String(format: "%02d Days Left", left)).font(.custom("AvenirNext-Medium", size: 13)).tracking(0.5)
                        .foregroundStyle(Color(hex: "#D6C49A")).lineLimit(1).fixedSize()
                }
                LRClockRing(day: progress.day, maxDays: maxDays, time: progress.time)
            }
            .contentShape(Rectangle())
        }
        .accessibilityLabel("Day \(progress.day) of \(maxDays), \(left) days left\(progress.time.map { ", about \($0)" } ?? ""). Change the day or time")
        .accessibilityIdentifier("doomsday-clock")
    }

    private func setDay(_ d: Int) { Feedback.tap(); model.update(loaded.pack.id) { $0.day = d } }
    private func setTime(_ t: String?) { Feedback.tap(); model.update(loaded.pack.id) { $0.time = t } }
}

/// The ring clock beside the Day plate. With the time he gave, the ring fills through the in-game day (which
/// turns over at 6:00) with a gold hand and the time in the middle. Without one it doesn't make a time up:
/// the ring fills by the days gone out of the clock's days, with a tick for each day and "9/13" in the middle.
struct LRClockRing: View {
    let day: Int
    let maxDays: Int
    let time: String?

    var body: some View {
        let days = max(maxDays, 1)
        ZStack {
            Circle().fill(Color(hex: "#0E141B"))
            Circle().strokeBorder(Color(hex: "#D4D0C3"), lineWidth: 2)
            if time == nil {
                ForEach(0..<days, id: \.self) { i in
                    Rectangle().fill(Color(hex: "#D4D0C3").opacity(0.7)).frame(width: 1, height: 4)
                        .frame(maxHeight: .infinity, alignment: .top).padding(.top, 4)
                        .rotationEffect(.degrees(Double(i) / Double(days) * 360))
                }
            }
            Circle().trim(from: 0, to: fill).stroke(LR.teal.opacity(0.85), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .rotationEffect(.degrees(-90)).padding(7)
            if time != nil {
                Capsule().fill(Color(hex: "#E0B85A")).frame(width: 2, height: 16)
                    .offset(y: -8)
                    .frame(width: 60, height: 60)
                    .rotationEffect(.degrees(Double(fill) * 360))
            }
            Text(time ?? "\(day)/\(days)").font(.custom("AvenirNext-DemiBold", size: 13)).monospacedDigit()
                .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7)
                .padding(.horizontal, 3).background(Color(hex: "#0E141B").opacity(0.8))
        }
        .frame(width: 60, height: 60)
        .accessibilityHidden(true)
    }

    /// How far round the ring is lit: through the day when the time is known, else through the clock's days.
    private var fill: CGFloat {
        if let t = time, let h = Double(t.prefix(2)) {
            let start = 6.0   // the in-game day turns over at 6:00
            return CGFloat(((h - start + 24).truncatingRemainder(dividingBy: 24)) / 24)
        }
        return CGFloat(min(max(Double(day) / Double(max(maxDays, 1)), 0), 1))
    }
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
    var folded: Bool? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(title).font(.custom("AvenirNext-Italic", size: 23)).foregroundStyle(.white)
                .lineLimit(2).minimumScaleFactor(0.8)
            Text("\(kind) · \(done) of \(total) done").font(.custom("AvenirNext-Regular", size: 13)).foregroundStyle(LR.dim)
                .lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            FoldMark(folded: folded, ink: LR.dim)
        }
        .padding(.top, 10).padding(.bottom, 2)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}
