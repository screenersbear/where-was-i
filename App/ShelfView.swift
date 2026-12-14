import SwiftUI

/// The home screen: every game's guide as a 3D book floating on paper, in a row that turns with a
/// swipe, like the notebooks on his Documenting Fictions shelf. It opens on the last game played.
/// Tapping the front book swings its cover open; its fore-edge tabs open a part straight away.
struct ShelfView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var turn = Glide()
    @State private var dragStart: Double?
    /// When the last swipe ended. A book opens only on a clean tap, never during or just after a swipe.
    @State private var swipedAt = Date.distantPast
    @State private var cover = Glide()
    @State private var openingID: String?
    /// Screen tests and Reduce Motion get a still shelf: no float, no glides.
    private var still: Bool { reduceMotion || ProcessInfo.processInfo.arguments.contains("-uiTest") }
    @State private var showSettings = false

    static let book = BookSize(w: 206, h: 286, t: 40)
    private let spacing: CGFloat = 166
    /// How far below the eye the books float: the eye looks down a little, so each top edge shows.
    private let drop: CGFloat = 230
    private var count: Int { model.packs.count }
    private var front: Int { min(max(Int(turn.to.rounded()), 0), max(count - 1, 0)) }

    var body: some View {
        ZStack {
            Color.paper.ignoresSafeArea()
            VStack(spacing: 0) {
                topBar
                if model.packs.isEmpty {
                    Spacer()
                    Text("No game packs yet. The Mac setup adds them.")
                        .font(.callout).foregroundStyle(Color.ink.opacity(0.85))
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
            cover = Glide()
            openingID = nil
            if let last = model.saved.lastPackID, let i = model.packs.firstIndex(where: { $0.id == last }) {
                turn = Glide(from: Double(i), to: Double(i))
            }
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
        let distance: Double
    }

    private func stage(_ size: CGSize) -> some View {
        let camera = BookCamera(center: CGPoint(x: size.width / 2, y: size.height * 0.5 - drop), distance: 1080)
        return TimelineView(.animation(minimumInterval: 1 / 30, paused: still)) { timeline in
            let books = placed(camera: camera, t: still ? 0 : timeline.date.timeIntervalSinceReferenceDate)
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

    /// Every book where it stands this frame, furthest first so nearer books draw over it.
    private func placed(camera: BookCamera, t: Double) -> [Placed] {
        let now = Date()
        let pos: Double = turn.value(at: now)
        let opening: Double = cover.value(at: now)
        var books: [Placed] = []
        for i in model.packs.indices {
            let distance: Double = abs(Double(i) - pos)
            let geo = geometry(i, camera: camera, t: t, pos: pos, opening: opening)
            books.append(Placed(id: i, geo: geo, fog: min(0.55, distance * 0.38), distance: distance))
        }
        return books.sorted { a, b in a.distance == b.distance ? a.id < b.id : a.distance > b.distance }
    }

    private func geometry(_ i: Int, camera: BookCamera, t: Double, pos: Double, opening: Double) -> BookGeometry {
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
            guard cleanTap else { return }
            if isFront { open(loaded) } else { Feedback.tap(); glide(to: Double(i)) }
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
                Button { if cleanTap { open(loaded, route: Self.tabs[n].route(model.progress(loaded.id))) } } label: {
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
        DragGesture(minimumDistance: 6)
            .onChanged { value in
                guard openingID == nil else { return }
                swipedAt = Date()
                if dragStart == nil { dragStart = turn.value(at: Date()) }
                let v = clamp((dragStart ?? 0) - Double(value.translation.width / spacing), give: 0.35)
                turn = Glide(from: v, to: v)
            }
            .onEnded { value in
                swipedAt = Date()
                guard let start = dragStart else { return }
                dragStart = nil
                let target = clamp((start - Double(value.predictedEndTranslation.width / spacing)).rounded(), give: 0)
                if Int(target) != Int(start.rounded()) { Feedback.tap() }
                glide(to: target)
            }
    }

    /// True only for a tap that isn't part of a swipe: no swipe in progress and none in the last moment.
    private var cleanTap: Bool { dragStart == nil && Date().timeIntervalSince(swipedAt) > 0.4 }

    private func glide(to target: Double) {
        let now = Date()
        turn = Glide(from: turn.value(at: now), to: target, start: now, duration: still ? 0 : 0.45)
    }

    private func clamp(_ value: Double, give: Double) -> Double {
        min(max(value, -give), Double(max(count - 1, 0)) + give)
    }

    private func open(_ loaded: LoadedPack, route: Route? = nil) {
        guard openingID == nil else { return }
        Feedback.tap()
        if still { model.open(loaded.id, route: route); return }
        openingID = loaded.id
        cover = Glide(from: 0, to: 1, start: Date(), duration: 0.56)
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
            Text(loaded.pack.line ?? loaded.pack.platform).font(.callout).foregroundStyle(Color.ink.opacity(0.85))
            Text(status).font(.footnote).foregroundStyle(Color.ink.opacity(0.8))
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

/// A value that eases from one number to another over time; read it each frame of the shelf's timeline.
struct Glide {
    var from: Double = 0
    var to: Double = 0
    var start = Date.distantPast
    var duration: Double = 0

    func value(at now: Date) -> Double {
        guard duration > 0 else { return to }
        let x = min(1, max(0, now.timeIntervalSince(start) / duration))
        return from + (to - from) * (1 - pow(1 - x, 3))
    }
}
