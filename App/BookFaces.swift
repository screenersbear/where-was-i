import SwiftUI

/// What is drawn on each face of a guide book. The flat faces are drawn once into pictures and
/// kept, so turning the shelf only moves pictures around.
@MainActor
enum BookArt {
    private static var kept: [String: UIImage] = [:]

    static func image(_ face: BookFace, _ loaded: LoadedPack, size: CGSize) -> UIImage? {
        let key = "\(loaded.id)|\(face)|\(Int(size.width))x\(Int(size.height))"
        if let found = kept[key] { return found }
        let renderer = ImageRenderer(content: FaceDrawing(face: face, loaded: loaded).frame(width: size.width, height: size.height))
        renderer.scale = 3
        let made = renderer.uiImage
        kept[key] = made
        return made
    }

    /// The game's own cover art, fetched onto his Mac at install time, read from disk once.
    static func cover(_ loaded: LoadedPack) -> UIImage? {
        let key = "\(loaded.id)|art"
        if let found = kept[key] { return found }
        guard let art = loaded.image(loaded.pack.cover) else { return nil }
        kept[key] = art
        return art
    }
}

/// One face of a book, as a flat picture.
struct FaceDrawing: View {
    let face: BookFace
    let loaded: LoadedPack

    var body: some View {
        let style = PackStyle(loaded.pack.theme)
        switch face {
        case .front: PrintedCover(loaded: loaded)
        case .spine: Spine(title: loaded.pack.title, style: style)
        case .edge: PageLines(vertical: true).background(Color.paper).overlay(Color.ink.opacity(0.07))
        case .top: PageLines(vertical: false).background(Color.paper)
        case .page: TitlePage(loaded: loaded, style: style)
        case .inside:
            Color.paper.overlay(Rectangle().strokeBorder(style.spine, lineWidth: 5))
        case .tabs: ForeEdgeTabs(style: style)
        }
    }
}

/// The front: the game's cover art filling it, or a printed cover when there's no art yet.
struct CoverFace: View {
    let loaded: LoadedPack
    let size: CGSize

    var body: some View {
        Group {
            if let art = BookArt.cover(loaded) {
                Image(uiImage: art).resizable().scaledToFill()
                    .frame(width: size.width, height: size.height).clipped()
            } else if loaded.id.hasPrefix("demo") && ProcessInfo.processInfo.arguments.contains("-uiTest") {
                // Screen tests have no game art: a made-up picture stands in, so the screenshots show
                // how real cover art sits on the book.
                StandInArt(style: PackStyle(loaded.pack.theme))
            } else if let made = BookArt.image(.front, loaded, size: size) {
                Image(uiImage: made).resizable()
            }
        }
        // Where the board folds at the spine: a crisp line, no gloss.
        .overlay(alignment: .leading) {
            Rectangle().fill(Color.ink.opacity(0.22)).frame(width: 1).padding(.leading, 7)
        }
    }
}

/// A printed cover drawn from the pack's own colours: its platform in small capitals, the title set
/// straight on the colour in the game's type, the world's line drawing, and a band of the second colour.
struct PrintedCover: View {
    let loaded: LoadedPack

    var body: some View {
        let style = PackStyle(loaded.pack.theme)
        GeometryReader { geo in
            let w = geo.size.width
            ZStack(alignment: .topLeading) {
                style.ground
                MotifShape(kind: style.motif ?? "rings").stroke(style.accent.opacity(0.35), lineWidth: 1)
                    .frame(width: w * 1.1, height: w * 1.1).offset(x: w * 0.2, y: geo.size.height * 0.2)
                VStack(alignment: .leading, spacing: w * 0.03) {
                    Text(loaded.pack.platform.uppercased()).font(.system(size: w * 0.055, weight: .bold))
                        .tracking(w * 0.01).foregroundStyle(style.accent)
                    Rectangle().fill(style.accent).frame(width: w * 0.18, height: 2)
                    Text(loaded.pack.title).font(style.title(w * 0.13)).foregroundStyle(style.ink)
                        .lineLimit(4).minimumScaleFactor(0.6)
                    Spacer(minLength: 0)
                }
                .padding(.leading, w * 0.12).padding(.trailing, w * 0.08).padding(.top, w * 0.12)
                VStack {
                    Spacer()
                    HStack {
                        Text("THE GUIDE").font(.system(size: w * 0.05, weight: .bold)).tracking(w * 0.012)
                        Spacer()
                    }
                    .foregroundStyle(style.ground)
                    .padding(.leading, w * 0.12).frame(height: w * 0.16)
                    .background(style.accent)
                }
            }
            .clipped()
        }
    }
}

/// The spine: the spine colour, bands of the game's colour top and bottom, and the title running down.
struct Spine: View {
    let title: String
    let style: PackStyle

    var body: some View {
        GeometryReader { geo in
            let t = geo.size.width
            ZStack {
                style.spine
                VStack(spacing: 0) {
                    Rectangle().fill(style.accent).frame(height: 3).padding(.top, t * 0.5)
                    Spacer()
                    Rectangle().fill(style.accent).frame(height: 3).padding(.bottom, t * 0.5)
                }
                Text(title.uppercased()).font(style.title(t * 0.34)).tracking(t * 0.04)
                    .foregroundStyle(style.accent).lineLimit(1).minimumScaleFactor(0.5)
                    .frame(width: geo.size.height * 0.72)
                    .rotationEffect(.degrees(90))
            }
            .overlay(Color.ink.opacity(0.18))
        }
    }
}

/// The page under the cover, seen as it swings open.
struct TitlePage: View {
    let loaded: LoadedPack
    let style: PackStyle

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("WHERE WAS I").font(.system(size: 8, weight: .bold)).tracking(1.4).foregroundStyle(Color.ink)
            Rectangle().fill(style.spine).frame(width: 24, height: 2)
            Text(loaded.pack.title).font(style.title(18)).foregroundStyle(Color.ink).lineLimit(3)
            Spacer()
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.paper)
    }
}

/// The fine lines of the page ends, on the fore-edge and the top.
struct PageLines: View {
    let vertical: Bool

    var body: some View {
        Canvas { ctx, size in
            var path = Path()
            let span = vertical ? size.width : size.height
            var at: CGFloat = 1.2
            while at < span {
                if vertical {
                    path.move(to: CGPoint(x: at, y: 0)); path.addLine(to: CGPoint(x: at, y: size.height))
                } else {
                    path.move(to: CGPoint(x: 0, y: at)); path.addLine(to: CGPoint(x: size.width, y: at))
                }
                at += 2.4
            }
            ctx.stroke(path, with: .color(Color.ink.opacity(0.13)), lineWidth: 0.6)
        }
    }
}

/// The colour-coded tabs on the fore-edge, like a strategy guide's chapter tabs. The words are
/// drawn here; the buttons that open each part sit over them on the shelf.
struct ForeEdgeTabs: View {
    let style: PackStyle
    static let names = ["SPOT", "QUESTS", "ASK", "STATS"]

    var body: some View {
        GeometryReader { geo in
            let h = (geo.size.height * 0.66) / CGFloat(Self.names.count)
            VStack(spacing: 0) {
                ForEach(Self.names.indices, id: \.self) { i in
                    let light = i % 2 == 0
                    ZStack(alignment: .trailing) {
                        Rectangle().fill(light ? style.accent : style.spine)
                        Text(Self.names[i]).font(.system(size: 6.5, weight: .bold)).tracking(0.6)
                            .foregroundStyle(light ? style.ground : style.accent)
                            .fixedSize().rotationEffect(.degrees(90))
                            .frame(width: BookGeometry.tabReach)
                    }
                    .frame(height: h - 3).padding(.bottom, 3)
                }
                Spacer(minLength: 0)
            }
            .padding(.top, geo.size.height * 0.06)
        }
    }

    /// Where each tab is on the tabs face, so the shelf can lay a button over it.
    static func rect(_ i: Int, in size: CGSize) -> CGRect {
        let h = (size.height * 0.66) / CGFloat(names.count)
        return CGRect(x: size.width - BookGeometry.tabReach, y: size.height * 0.06 + CGFloat(i) * h,
                      width: BookGeometry.tabReach, height: h - 3)
    }
}

/// A made-up cover picture for the screen tests: flat bands of hills under a low sun.
struct StandInArt: View {
    let style: PackStyle

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                style.accent2.opacity(0.9)
                Circle().fill(style.accent).frame(width: w * 0.5).position(x: w * 0.62, y: h * 0.42)
                Hill(rise: 0.55, phase: 0.2).fill(style.panel)
                Hill(rise: 0.68, phase: 1.3).fill(style.ground)
                Text("MADE-UP COVER").font(.system(size: w * 0.05, weight: .bold)).tracking(1.2)
                    .foregroundStyle(style.ink).position(x: w * 0.5, y: h * 0.9)
            }
        }
    }
}

/// One band of hills for the stand-in cover.
struct Hill: Shape {
    var rise: CGFloat
    var phase: CGFloat

    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: 0, y: r.maxY))
            for i in 0...24 {
                let x = r.width * CGFloat(i) / 24
                let y = r.height * rise + sin(CGFloat(i) / 24 * .pi * 2 + phase) * r.height * 0.05
                p.addLine(to: CGPoint(x: x, y: y))
            }
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
            p.closeSubpath()
        }
    }
}
