import SwiftUI

/// Each game's own line drawing, faint behind the top of its pages: a clock face, streams, or rings.
struct MotifShape: Shape {
    let kind: String

    func path(in r: CGRect) -> Path {
        switch kind {
        case "clock": return clock(r)
        case "streams": return streams(r)
        case "journal": return journal(r)
        default: return rings(r)
        }
    }

    private func clock(_ r: CGRect) -> Path {
        Path { p in
            let c = CGPoint(x: r.midX, y: r.midY), R = min(r.width, r.height) / 2
            for f in [1.0, 0.86, 0.55, 0.08] as [CGFloat] { p.addEllipse(in: CGRect(x: c.x - R * f, y: c.y - R * f, width: 2 * R * f, height: 2 * R * f)) }
            for i in 0..<13 {
                let a = CGFloat(i) / 13 * 2 * .pi - .pi / 2
                p.move(to: CGPoint(x: c.x + cos(a) * R * 0.86, y: c.y + sin(a) * R * 0.86))
                p.addLine(to: CGPoint(x: c.x + cos(a) * R, y: c.y + sin(a) * R))
            }
            p.move(to: c); p.addLine(to: CGPoint(x: c.x + R * 0.5 * cos(-1.1), y: c.y + R * 0.5 * sin(-1.1)))
            p.move(to: c); p.addLine(to: CGPoint(x: c.x + R * 0.78 * cos(0.6), y: c.y + R * 0.78 * sin(0.6)))
        }
    }

    /// A journal page: ruled lines, a margin and a pencil sketch of hills, like Arthur's journal.
    private func journal(_ r: CGRect) -> Path {
        Path { p in
            for i in 1...9 {
                let y = r.minY + r.height * CGFloat(i) / 10
                p.move(to: CGPoint(x: r.minX, y: y)); p.addLine(to: CGPoint(x: r.maxX, y: y))
            }
            p.move(to: CGPoint(x: r.minX + r.width * 0.12, y: r.minY)); p.addLine(to: CGPoint(x: r.minX + r.width * 0.12, y: r.maxY))
            p.move(to: CGPoint(x: r.minX + r.width * 0.2, y: r.midY + r.height * 0.15))
            p.addCurve(to: CGPoint(x: r.maxX - r.width * 0.05, y: r.midY + r.height * 0.1),
                       control1: CGPoint(x: r.midX - r.width * 0.1, y: r.minY + r.height * 0.15),
                       control2: CGPoint(x: r.midX + r.width * 0.15, y: r.midY + r.height * 0.35))
        }
    }

    private func streams(_ r: CGRect) -> Path {
        Path { p in
            for line in 0..<7 {
                let base = r.height * (0.2 + CGFloat(line) * 0.1), phase = CGFloat(line) * 0.7
                for i in 0...40 {
                    let x = r.width * CGFloat(i) / 40
                    let y = base + sin(CGFloat(i) / 40 * .pi * 2.4 + phase) * r.height * 0.07
                    if i == 0 { p.move(to: CGPoint(x: x, y: y)) } else { p.addLine(to: CGPoint(x: x, y: y)) }
                }
            }
        }
    }

    private func rings(_ r: CGRect) -> Path {
        Path { p in
            let c = CGPoint(x: r.midX, y: r.midY), R = min(r.width, r.height) / 2
            for i in 1...6 {
                let f = CGFloat(i) / 6
                p.addEllipse(in: CGRect(x: c.x - R * f, y: c.y - R * f * 0.9, width: 2 * R * f, height: 1.8 * R * f))
            }
        }
    }
}

/// The top of a game's home page: a small flat copy of its book, its platform and its title, over the
/// world's line drawing.
struct HomeHeader: View {
    @Environment(\.packStyle) private var style
    let loaded: LoadedPack

    var body: some View {
        HStack(alignment: .bottom, spacing: 16) {
            CoverFace(loaded: loaded, size: CGSize(width: 66, height: 92))
                .frame(width: 66, height: 92).clipped()
                .background(Rectangle().fill(style.depth).offset(x: 4, y: 4))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Eyebrow(text: "\(loaded.pack.platform) · Guide", rule: false)
                Text(loaded.pack.title).font(style.title(30)).foregroundStyle(style.ink)
                    .lineLimit(3).minimumScaleFactor(0.7)
                    .accessibilityIdentifier("pack-title")
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 8)
        .background(alignment: .topTrailing) {
            MotifShape(kind: style.motif ?? "rings").stroke(style.accent.opacity(0.14), lineWidth: 1)
                .frame(width: 260, height: 260).offset(x: 90, y: -110)
                .accessibilityHidden(true)
        }
    }
}

/// Lightning Returns' doomsday clock as the page's one big idea: a dial of the days, the day and time
/// in the middle, and ring buttons to change the day.
struct DoomsdayDial: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    let pack: Pack
    let progress: GameProgress

    var body: some View {
        let clock = pack.clock
        let last = clock?.extraDay ?? clock?.maxDays ?? 13
        let maxDays = clock?.maxDays ?? last
        VStack(spacing: 14) {
            HStack(spacing: 18) {
                RingButton(icon: "minus", label: "One day back", color: style.ink) { setDay(max(1, progress.day - 1)) }
                    .disabled(progress.day <= 1)
                ZStack {
                    ForEach(1...last, id: \.self) { d in daySegment(d, of: last) }
                    VStack(spacing: 0) {
                        Text("DAY").font(.system(size: 11, weight: .bold)).tracking(1.6).foregroundStyle(style.dim)
                        Text("\(progress.day)").font(style.title(56)).monospacedDigit().foregroundStyle(style.ink)
                        Text(progress.time ?? "--:--").font(.system(size: 13, weight: .medium)).monospacedDigit()
                            .foregroundStyle(style.accent)
                    }
                }
                .frame(width: 176, height: 176)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Day \(progress.day) of \(maxDays)\(progress.time.map { ", about \($0)" } ?? "")")
                RingButton(icon: "plus", label: "One day on", color: style.ink) { setDay(min(last, progress.day + 1)) }
                    .disabled(progress.day >= last)
            }
            HStack(spacing: 10) {
                Text("\(max(maxDays - progress.day, 0)) days left of \(maxDays)").font(.footnote).foregroundStyle(style.dim)
                Spacer()
                Menu {
                    Button("I don't know") { setTime(nil) }
                    ForEach(0..<24, id: \.self) { h in Button(String(format: "%02d:00", h)) { setTime(String(format: "%02d:00", h)) } }
                } label: {
                    Label(progress.time == nil ? "Set the time" : "Change the time", systemImage: "clock")
                        .font(.system(size: 13, weight: .semibold)).foregroundStyle(style.ink)
                        .padding(.horizontal, 12).frame(minHeight: 44)
                        .overlay(GuideShape().strokeBorder(style.accent.opacity(0.7), lineWidth: 1.5).padding(.vertical, 4))
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// One day's arc around the dial: days gone are filled, today is the game's colour, days to come are a thin line.
    private func daySegment(_ d: Int, of total: Int) -> some View {
        let gap = 0.012, span = 1.0 / Double(total)
        let start = Double(d - 1) * span + gap, end = Double(d) * span - gap
        let gone = d < progress.day, today = d == progress.day
        return Circle().trim(from: start, to: end)
            .stroke(today ? style.accent : (gone ? style.dim : style.ink.opacity(0.2)),
                    style: StrokeStyle(lineWidth: today ? 12 : (gone ? 8 : 2), lineCap: .butt))
            .rotationEffect(.degrees(-90))
            .padding(8)
    }

    private func setDay(_ d: Int) { Feedback.tap(); model.update(pack.id) { $0.day = d } }
    private func setTime(_ t: String?) { Feedback.tap(); model.update(pack.id) { $0.time = t } }
}

/// For games told in chapters: the chapter number big, its name, and a row of numbered stops.
struct ChapterHero: View {
    @Environment(\.packStyle) private var style
    let pack: Pack
    let chapter: Int
    var part: String? = nil

    var body: some View {
        let chapters = pack.chapters ?? []
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .lastTextBaseline, spacing: 14) {
                // A world's place in the order isn't a number the game shows, so only real chapters get one.
                if pack.story == nil {
                    Text("\(chapter)").font(style.title(72)).monospacedDigit().foregroundStyle(style.accent)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Eyebrow(text: pack.story != nil ? "You're in" : pack.chapter(chapter)?.label ?? "Chapter \(chapter) of \(chapters.count)",
                            rule: false)
                    Text(pack.chapter(chapter)?.title ?? "").font(style.title(22)).foregroundStyle(style.ink)
                        .lineLimit(2).minimumScaleFactor(0.8)
                    if let part { Text(part).font(.callout.weight(.semibold)).foregroundStyle(style.dim) }
                }
            }
            HStack(spacing: 4) {
                ForEach(chapters) { c in
                    Rectangle()
                        .fill(c.number < chapter ? style.dim : (c.number == chapter ? style.accent : style.ink.opacity(0.18)))
                        .frame(height: c.number == chapter ? 8 : 4)
                }
            }
            .frame(height: 8, alignment: .bottom)
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }
}
