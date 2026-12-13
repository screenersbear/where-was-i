import SwiftUI

/// The home screen: every game pack as a guide book on a turning ring, like his Documenting Fictions shelf.
struct ShelfView: View {
    @EnvironmentObject var model: AppModel
    @State private var angle: Double = 0
    @State private var dragStart: Double?
    @State private var showSettings = false

    private var count: Int { max(model.packs.count, 1) }
    private var stepAngle: Double { 360 / Double(count) }

    /// Index of the book facing him.
    private var front: Int {
        let i = Int((-angle / stepAngle).rounded()) % count
        return i < 0 ? i + count : i
    }

    var body: some View {
        ZStack {
            Color.paper.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("WHERE WAS I")
                        .font(.system(size: 13, weight: .bold)).tracking(1.4)
                        .foregroundStyle(Color.ink)
                        .accessibilityIdentifier("shelf-title")
                    Spacer()
                    Button { Feedback.tap(); showSettings = true } label: {
                        Image(systemName: "gearshape").font(.body.weight(.light))
                            .frame(width: 44, height: 44)
                    }
                    .foregroundStyle(Color.ink)
                    .accessibilityLabel("Backups and settings")
                }
                .padding(.horizontal, 20)
                Spacer(minLength: 12)
                if model.packs.isEmpty {
                    Text("No game packs yet. The Mac setup adds them.")
                        .font(.callout).foregroundStyle(Color.ink.opacity(0.7))
                        .frame(maxWidth: .infinity)
                } else {
                    ring.frame(height: 340)
                }
                Spacer(minLength: 12)
                if let loaded = model.packs.indices.contains(front) ? model.packs[front] : nil {
                    caption(loaded)
                }
            }
            .padding(.vertical, 12)
        }
        .sheet(isPresented: $showSettings) { SettingsView() }
    }

    private var ring: some View {
        GeometryReader { geo in
            let radius = min(geo.size.width * 0.36, 150)
            ZStack {
                ForEach(Array(model.packs.enumerated()), id: \.element.id) { index, loaded in
                    let a = (Double(index) * stepAngle + angle) * .pi / 180
                    let depth = cos(a)
                    CoverView(loaded: loaded)
                        .frame(width: 168, height: 236)
                        .rotation3DEffect(.radians(-a * 0.45), axis: (x: 0, y: 1, z: 0), perspective: 0.55)
                        .scaleEffect(0.64 + 0.36 * (depth + 1) / 2)
                        .opacity(0.45 + 0.55 * (depth + 1) / 2)
                        .offset(x: sin(a) * radius, y: (1 - depth) * -10)
                        .zIndex(depth)
                        .shadow(color: .black.opacity(0.18 * (depth + 1) / 2), radius: 18, y: 14)
                        .onTapGesture { tapped(index) }
                        .accessibilityIdentifier("cover-\(loaded.id)")
                        .accessibilityAddTraits(.isButton)
                        .accessibilityLabel("\(loaded.pack.title) guide")
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 8)
                .onChanged { value in
                    if dragStart == nil { dragStart = angle }
                    angle = (dragStart ?? 0) + Double(value.translation.width) * 0.45
                }
                .onEnded { _ in
                    dragStart = nil
                    Feedback.tap()
                    withAnimation(Motion.slow) { angle = (angle / stepAngle).rounded() * stepAngle }
                })
        }
    }

    private func caption(_ loaded: LoadedPack) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(loaded.pack.title).font(.custom("Georgia", size: 24)).foregroundStyle(Color.ink)
            Text(loaded.pack.line ?? loaded.pack.platform)
                .font(.callout).foregroundStyle(Color.ink.opacity(0.65))
            let p = model.progress(loaded.id)
            Text(p.isEmpty ? "Not started in this app yet" : "Day \(p.day) · last opened \(p.updatedAt.formatted(.relative(presentation: .named)))")
                .font(.footnote).foregroundStyle(Color.ink.opacity(0.55))
            Button { Feedback.tap(); model.open(loaded.id) } label: {
                Text("Open guide").font(.body.weight(.medium))
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .foregroundStyle(Color.paper)
                    .background(Color.ink, in: RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(PressStyle())
            .padding(.top, 8)
            .accessibilityIdentifier("open-guide")
        }
        .padding(.horizontal, 20)
        .animation(Motion.calm, value: loaded.id)
    }

    private func tapped(_ index: Int) {
        Feedback.tap()
        if index == front {
            model.open(model.packs[index].id)
        } else {
            // Turn the shortest way to the tapped book.
            var target = -Double(index) * stepAngle
            while target - angle > 180 { target -= 360 }
            while angle - target > 180 { target += 360 }
            withAnimation(Motion.slow) { angle = target }
        }
    }
}

/// A guide book cover: the game's cover art when the Mac setup fetched it, otherwise one drawn from the
/// pack's own colours.
struct CoverView: View {
    let loaded: LoadedPack

    var body: some View {
        let style = PackStyle(loaded.pack.theme)
        ZStack(alignment: .leading) {
            if let art = loaded.image(loaded.pack.cover) {
                Image(uiImage: art).resizable().scaledToFill()
            } else {
                style.ground
                VStack(alignment: .leading, spacing: 8) {
                    Text(loaded.pack.platform.uppercased())
                        .font(.system(size: 10, weight: .bold)).tracking(1.2).foregroundStyle(style.accent)
                    Spacer()
                    Text(loaded.pack.title).font(style.title(26)).foregroundStyle(style.ink)
                        .lineLimit(3).minimumScaleFactor(0.7)
                    Rectangle().fill(style.accent).frame(width: 36, height: 2)
                    Text("Guide").font(.system(size: 11, weight: .medium)).foregroundStyle(style.dim)
                }
                .padding(.leading, 24).padding(.trailing, 14).padding(.vertical, 18)
            }
            // The book's spine, so it reads as a book and not a card.
            LinearGradient(colors: [.black.opacity(0.35), .black.opacity(0.05), .clear],
                           startPoint: .leading, endPoint: .trailing)
                .frame(width: 14)
        }
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(.black.opacity(0.08)))
    }
}
