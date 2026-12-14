import SwiftUI

// Red Dead Redemption 2's own menus (refs/STYLE.md): grainy near-black, "CHAPTER" in white condensed
// capitals with the camp beside it over a fading rule, the log's tabs as condensed capitals with a red bar
// under the one you're on, a summary tile with a paper map, grey mission bars with a gold medal once done
// and a deep red outline on the picked one, a checklist of square boxes with red ticks, and the journal's
// handwriting on paper. The rows and the checklist are in RDRLog.swift.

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

struct RDRHeader: View {
    let loaded: LoadedPack
    let progress: GameProgress
    /// Opens his chapter's story.
    var onOpen: (() -> Void)? = nil
    /// Opens the chapter switch.
    var onChapter: (() -> Void)? = nil

    var body: some View {
        let pack = loaded.pack
        let chapter = progress.isEmpty ? nil : Engine(pack: pack).currentChapter(progress)
        VStack(alignment: .leading, spacing: 4) {
            // The way back to the shelf sits in the same row as the book's name, not in a bar of its own.
            HStack(spacing: 10) {
                ShelfButton().padding(.leading, -4)
                Text("\(pack.title) · \(pack.platform)".uppercased()).font(RD.cond(12)).tracking(1.2).foregroundStyle(RD.dim)
                    .lineLimit(1).minimumScaleFactor(0.8)
                    .accessibilityIdentifier("pack-title")
                Spacer(minLength: 0)
            }
            if let chapter {
                ChapterTap(open: onOpen, change: onChapter) {
                    HStack(alignment: .lastTextBaseline, spacing: 12) {
                        Text(pack.chapterName(chapter).uppercased()).font(RD.title(34)).foregroundStyle(.white)
                            .lineLimit(1).minimumScaleFactor(0.7)
                        if let title = pack.chapter(chapter)?.title {
                            Text(title.uppercased()).font(RD.cond(16, "DemiBold")).tracking(1.5).foregroundStyle(RD.dim)
                                .lineLimit(1).minimumScaleFactor(0.7)
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: 44)
                }
                .accessibilityAddTraits(.isHeader)
                if let part = Engine(pack: pack).partLabel(progress) {
                    Text(part.uppercased()).font(RD.cond(13, "DemiBold")).tracking(1.2).foregroundStyle(RD.dim)
                        .accessibilityIdentifier("part-label")
                }
            }
            LinearGradient(colors: [Color.white.opacity(0.85), Color.white.opacity(0.05)], startPoint: .leading, endPoint: .trailing)
                .frame(height: 2)
                .accessibilityHidden(true)
        }
    }
}

/// The log's tabs as condensed capitals, a red bar under the one you're on.
struct RDRTabs: View {
    let tabs: [MenuTab]
    let selection: String
    let pick: (String) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 16) {
                ForEach(tabs) { t in
                    let on = t.id == selection
                    Button { Feedback.tap(); pick(t.id) } label: {
                        Text(t.title.uppercased()).font(RD.cond(16, "Bold")).tracking(0.8)
                            .foregroundStyle(on ? RD.white : RD.dim)
                            .padding(.vertical, 8)
                            .overlay(alignment: .bottom) {
                                Rectangle().fill(on ? Look.rdrRed : .clear).frame(height: 3).offset(y: 2)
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

/// The summary tile over the list: a paper map with the chapter's region on it, how many are done,
/// where camp is (the chapter's own name), and a dash for each entry, white once done.
struct RDRSummary: View {
    let loaded: LoadedPack
    let progress: GameProgress
    let count: (done: Int, total: Int)

    var body: some View {
        let pack = loaded.pack
        let chapter = progress.isEmpty ? nil : Engine(pack: pack).currentChapter(progress)
        let info = chapter.flatMap { pack.chapter($0) }
        let area = info.flatMap { pack.area($0.area)?.name }
        HStack(alignment: .top, spacing: 14) {
            PaperMap(name: area ?? pack.title).frame(width: 124, height: 82)
            VStack(alignment: .leading, spacing: 6) {
                Text("\(count.done) OF \(count.total) DONE").font(RD.cond(18, "Bold")).tracking(0.8).foregroundStyle(RD.white)
                if let info {
                    Text([info.title, area].compactMap { $0 }.joined(separator: " · "))
                        .font(RD.cond(15, "Medium")).foregroundStyle(RD.dim).fixedSize(horizontal: false, vertical: true)
                }
                dashes
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    /// One dash per entry, up to 20; past that each dash stands for a share.
    private var dashes: some View {
        let n = max(1, min(count.total, 20))
        let lit = count.total == 0 ? 0 : Int((Double(count.done) / Double(count.total) * Double(n)).rounded(.down))
        return HStack(spacing: 3) {
            ForEach(0..<n, id: \.self) { i in
                Rectangle().fill(i < lit ? RD.white : RD.white.opacity(0.22)).frame(height: 3)
            }
        }
        .frame(maxWidth: 200)
        .accessibilityHidden(true)
    }
}

/// A scrap of paper map: contour lines, a road, and the region's name printed across it. Drawn here;
/// no game art.
struct PaperMap: View {
    let name: String

    var body: some View {
        ZStack(alignment: .leading) {
            LinearGradient(colors: [Color(hex: "#D3CAB3"), Color(hex: "#B9AF96")], startPoint: .topLeading, endPoint: .bottomTrailing)
            Canvas { ctx, size in
                var lines = Path()
                for k in 0..<5 {
                    let y = size.height * (0.15 + CGFloat(k) * 0.18)
                    lines.move(to: CGPoint(x: 0, y: y))
                    lines.addCurve(to: CGPoint(x: size.width, y: y + 8),
                                   control1: CGPoint(x: size.width * 0.3, y: y - 12), control2: CGPoint(x: size.width * 0.7, y: y + 18))
                }
                ctx.stroke(lines, with: .color(Color(hex: "#7D7360").opacity(0.45)), lineWidth: 0.8)
                var road = Path()
                road.move(to: CGPoint(x: size.width * 0.55, y: 0))
                road.addCurve(to: CGPoint(x: size.width, y: size.height * 0.7),
                              control1: CGPoint(x: size.width * 0.6, y: size.height * 0.4), control2: CGPoint(x: size.width * 0.8, y: size.height * 0.5))
                ctx.stroke(road, with: .color(Color(hex: "#3B3428").opacity(0.7)), style: StrokeStyle(lineWidth: 1.2, dash: [4, 3]))
            }
            Text(name.uppercased()).font(.custom("Futura-CondensedMedium", size: 15)).tracking(2)
                .foregroundStyle(Color(hex: "#2E2820")).lineLimit(1).minimumScaleFactor(0.6)
                .padding(.horizontal, 6)
        }
        .clipShape(TornEdge())
        .accessibilityHidden(true)
    }
}

struct RDRGroupHeader: View {
    let title: String
    let done: Int
    let total: Int
    var folded: Bool? = nil

    var body: some View {
        VStack(spacing: 4) {
            HStack(alignment: .lastTextBaseline) {
                Text(title.uppercased()).font(RD.cond(15, "Bold")).tracking(0.8).foregroundStyle(RD.white)
                Spacer()
                Text("\(done) of \(total)".uppercased()).font(RD.cond(14)).foregroundStyle(RD.dim)
                FoldMark(folded: folded, ink: RD.dim)
            }
            Rectangle().fill(RD.rule).frame(height: 1)
        }
        .padding(.top, 12)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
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
