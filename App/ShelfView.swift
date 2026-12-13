import SwiftUI

/// The home screen: every game's guide as a 3D book floating on paper, in a row that turns with a
/// swipe, like the notebooks on his Documenting Fictions shelf. It opens on the last game played.
/// Tapping the front book swings its cover open; its fore-edge tabs open a part straight away.
struct ShelfView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pos: Double = 0
    @State private var dragStart: Double?
    @State private var opening = 0.0
    @State private var openingID: String?
    @State private var showSettings = false

    static let book = BookSize(w: 206, h: 286, t: 40)
    private let spacing: CGFloat = 166
    /// How far below the eye the books float: the eye looks down a little, so each top edge shows.
    private let drop: CGFloat = 230
    private var count: Int { model.packs.count }
    private var front: Int { min(max(Int(pos.rounded()), 0), max(count - 1, 0)) }

    var body: some View {
        ZStack {
            Color.paper.ignoresSafeArea()
            VStack(spacing: 0) {
                topBar
                if model.packs.isEmpty {
                    Spacer()
                    Text("No game packs yet. The Mac setup adds them.")
                        .font(.callout).foregroundStyle(Color.ink.opacity(0.7))
                    Spacer()
                } else {
                    GeometryReader { geo in stage(geo.size) }
                        .frame(minHeight: 360)
                    caption(model.packs[front])
                }
            }
        }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .onAppear {
            opening = 0
            openingID = nil
            if let last = model.saved.lastPackID, let i = model.packs.firstIndex(where: { $0.id == last }) { pos = Double(i) }
        }
    }

    private var topBar: some View {
        HStack {
            Text("WHERE WAS I")
                .font(.system(size: 13, weight: .bold)).tracking(2)
                .foregroundStyle(Color.ink)
                .accessibilityIdentifier("shelf-title")
            Spacer()
            RingButton(icon: "gearshape", label: "Backups and settings") { showSettings = true }
        }
        .padding(.horizontal, 16)
    }

    // MARK: The books

    private struct Placed: Identifiable {
        let id: Int
        let geo: BookGeometry
        let fog: Double
    }

    private func stage(_ size: CGSize) -> some View {
        let camera = BookCamera(center: CGPoint(x: size.width / 2, y: size.height * 0.5 - drop), distance: 1080)
        return TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { timeline in
            let t = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
            let books = model.packs.indices.map { i in
                Placed(id: i, geo: geometry(i, camera: camera, t: t), fog: min(0.55, abs(Double(i) - pos) * 0.38))
            }
            .sorted { $0.fog > $1.fog }
            ZStack(alignment: .topLeading) {
                ForEach(books) { book in
                    floorShadow(book.geo, fog: book.fog)
                    ShelfBook(loaded: model.packs[book.id], geometry: book.geo, fog: book.fog, tabs: book.fog < 0.05)
                }
                ForEach(books) { book in targets(book.id, book.geo) }
            }
            .frame(width: size.width, height: size.height, alignment: .topLeading)
        }
        .contentShape(Rectangle())
        .gesture(turning)
    }

    private func geometry(_ i: Int, camera: BookCamera, t: Double) -> BookGeometry {
        let k = Double(i) - pos
        let phase = t * 2 * .pi / 5.2 + Double(i) * 1.7
        var pose = BookPose()
        pose.x = CGFloat(k) * spacing
        pose.y = drop + CGFloat(sin(phase)) * 6
        pose.z = -CGFloat(abs(k)) * 204
        pose.yaw = -0.38 + k * 0.40 + sin(phase) * 0.025
        pose.pitch = -0.10
        pose.open = model.packs[i].id == openingID ? opening : 0
        return BookGeometry(size: Self.book, pose: pose, camera: camera)
    }

    /// A flat, crisp shadow on the floor under each book; it stays put while the book floats.
    private func floorShadow(_ geo: BookGeometry, fog: Double) -> some View {
        var still = geo.pose
        still.y = drop
        let floor = BookGeometry(size: geo.size, pose: still, camera: geo.camera).floor(gap: 18)
        return Ellipse().fill(Color.ink.opacity(0.09 * (1 - fog)))
            .frame(width: floor.width * 1.08, height: 14 * floor.width / Self.book.w)
            .position(floor.center)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// Buttons laid over the drawing: the front book opens, a book behind comes to the front, and the
    /// front book's fore-edge tabs open their part.
    @ViewBuilder
    private func targets(_ i: Int, _ geo: BookGeometry) -> some View {
        let loaded = model.packs[i]
        let box = geo.box(.front, CGRect(origin: .zero, size: geo.faceSize(.front)))
        let isFront = i == front
        Button {
            if isFront { open(loaded) } else { Feedback.tap(); withAnimation(Motion.slow) { pos = Double(i) } }
        } label: {
            Color.clear.frame(width: box.width, height: box.height).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .position(x: box.midX, y: box.midY)
        .accessibilityLabel(isFront ? "Open \(loaded.pack.title)" : "\(loaded.pack.title) guide")
        .accessibilityHint(isFront ? "" : "Brings it to the front")
        .accessibilityIdentifier("cover-\(loaded.id)")
        .zIndex(isFront ? 2 : 1)
        if isFront && openingID == nil && geo.isVisible(.tabs) {
            ForEach(Self.tabs.indices, id: \.self) { n in
                let rect = geo.box(.tabs, ForeEdgeTabs.rect(n, in: geo.faceSize(.tabs)))
                Button { open(loaded, route: Self.tabs[n].route(model.progress(loaded.id))) } label: {
                    Color.clear.frame(width: max(rect.width + 24, 44), height: max(rect.height, 44)).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .position(x: rect.midX - 6, y: rect.midY)
                .accessibilityLabel("Open at \(Self.tabs[n].name)")
                .accessibilityIdentifier("tab-\(n)")
                .zIndex(3)
            }
        }
    }

    private static let tabs: [(name: String, route: (GameProgress) -> Route)] = [
        ("Find my spot", { $0.isReplay ? .replayCheck : .findSpot }),
        ("Side quests", { _ in .sideQuests }),
        ("Ask a question", { _ in .ask }),
        ("My stats", { _ in .stats }),
    ]

    private var turning: some Gesture {
        DragGesture(minimumDistance: 10)
            .onChanged { value in
                guard openingID == nil else { return }
                if dragStart == nil { dragStart = pos }
                pos = clamp((dragStart ?? pos) - Double(value.translation.width / spacing), give: 0.35)
            }
            .onEnded { value in
                guard let start = dragStart else { return }
                dragStart = nil
                let target = clamp((start - Double(value.predictedEndTranslation.width / spacing)).rounded(), give: 0)
                if Int(target) != Int(start.rounded()) { Feedback.tap() }
                withAnimation(Motion.slow) { pos = target }
            }
    }

    private func clamp(_ value: Double, give: Double) -> Double {
        min(max(value, -give), Double(max(count - 1, 0)) + give)
    }

    private func open(_ loaded: LoadedPack, route: Route? = nil) {
        guard openingID == nil else { return }
        Feedback.tap()
        if reduceMotion { model.open(loaded.id, route: route); return }
        openingID = loaded.id
        withAnimation(Motion.open) { opening = 1 }
        Task {
            try? await Task.sleep(for: .milliseconds(560))
            model.open(loaded.id, route: route)
        }
    }

    // MARK: Under the books

    private func caption(_ loaded: LoadedPack) -> some View {
        let style = PackStyle(loaded.pack.theme)
        let p = model.progress(loaded.id)
        let status = p.isEmpty ? "Not started in this app yet"
            : (p.isReplay ? "Replaying" : "Day \(p.day)") + " · opened \(p.updatedAt.formatted(.relative(presentation: .named)))"
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                ForEach(model.packs.indices, id: \.self) { i in
                    Circle().fill(i == front ? Color.ink : .clear)
                        .overlay(Circle().strokeBorder(Color.ink, lineWidth: 1.2))
                        .frame(width: i == front ? 8 : 7, height: i == front ? 8 : 7)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.bottom, 10)
            .accessibilityElement()
            .accessibilityLabel("Book \(front + 1) of \(count)")
            Text(loaded.pack.title).font(style.title(26)).foregroundStyle(Color.ink)
                .lineLimit(2).minimumScaleFactor(0.8)
            Text(loaded.pack.line ?? loaded.pack.platform).font(.callout).foregroundStyle(Color.ink.opacity(0.7))
            Text(status).font(.footnote).foregroundStyle(Color.ink.opacity(0.6))
            Button { open(loaded) } label: {
                Text("OPEN THE GUIDE").font(.system(size: 13, weight: .semibold)).tracking(1.4)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .foregroundStyle(Color.paper)
            }
            .buttonStyle(PrintedButtonStyle(fill: .ink, depth: style.accent))
            .accessibilityLabel("Open guide")
            .accessibilityIdentifier("open-guide")
            .padding(.top, 10)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
        .animation(Motion.calm, value: loaded.id)
    }
}

/// One book on the shelf: only the faces turned toward him are drawn, each a flat picture placed in
/// the shelf's perspective. Books further back fade toward the paper.
struct ShelfBook: View {
    let loaded: LoadedPack
    let geometry: BookGeometry
    let fog: Double
    let tabs: Bool

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(BookFace.allCases.filter { ($0 != .tabs || tabs) && geometry.isVisible($0) }, id: \.self) { face in
                let s = geometry.faceSize(face)
                drawing(face, s)
                    .frame(width: s.width, height: s.height)
                    .overlay { if face != .tabs { Color.paper.opacity(fog) } }
                    .projectionEffect(ProjectionTransform(geometry.matrix(face)))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func drawing(_ face: BookFace, _ s: CGSize) -> some View {
        if face == .front {
            CoverFace(loaded: loaded, size: s)
        } else if let picture = BookArt.image(face, loaded, size: s) {
            Image(uiImage: picture).resizable()
        }
    }
}
