import SwiftUI

/// What the panel under the map says about the picked mark.
struct MapInfo {
    let mark: MapMark
    let kindLabel: String
    let status: String
    let line: String?
    let note: String?

    init(_ mark: MapMark, pack: Pack) {
        self.mark = mark
        let e = mark.entry
        if let step = pack.step(e.id) {
            kindLabel = step.chapter.map { pack.chapterName($0) } ?? (step.part.map { "Main quest \($0)" } ?? "Main quest")
        } else if let q = pack.quest(e.id) {
            kindLabel = q.category ?? (q.kind == "canvas" ? "Canvas of Prayers" : q.kind == "side" ? "Side quest" : q.kind.capitalized)
        } else {
            kindLabel = ""
        }
        switch e.state {
        case .done: status = "Done"
        case .started: status = e.isStory ? "You're on it" : "Started"
        case .open: status = "Open now"
        case .later: status = "Opens later"
        }
        line = e.state == .later ? e.needs : e.next
        note = mark.pin.note ?? (mark.pin.isArea ? "Somewhere around here." : nil)
    }
}

/// The picked mark's panel under the map, with Ask and Open quest, in the game's own panel.
/// With nothing picked it says how to pick, and keeps its place so the map doesn't jump.
struct MapPanel: View {
    @Environment(\.packStyle) private var style
    let info: MapInfo?
    let count: Int
    let waypoint: Bool
    let ask: () -> Void
    let open: () -> Void
    let setWaypoint: () -> Void

    var body: some View {
        Group {
            switch style.lookKind {
            case .lr: lrPanel
            case .rebirth: rebirthPanel
            case .rdr2: rdrPanel
            case .plain: plainPanel
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("map-panel")
    }

    private var hint: String { "Tap a mark to see the quest." }

    // MARK: Lightning Returns

    private var lrPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                // The log's thin wide lettering (LRInfoPanel), not a heavy bold italic.
                Text("QUEST INFORMATION").font(LR.wide(15, .regular)).tracking(3).foregroundStyle(.white)
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .accessibilityAddTraits(.isHeader)
                KinkRail(at: 0.5).stroke(LR.silver.opacity(0.7), lineWidth: 1).frame(height: 5)
                if let info {
                    HStack(alignment: .firstTextBaseline) {
                        Text(info.mark.entry.title).font(.custom("AvenirNext-Italic", size: 20)).foregroundStyle(.white)
                            .lineLimit(2).minimumScaleFactor(0.8)
                        Spacer(minLength: 6)
                        Text(info.status.uppercased()).font(LR.wide(9, .heavy)).tracking(1).foregroundStyle(LR.teal)
                    }
                    Text(info.kindLabel.uppercased() + " · " + info.mark.entry.whereText)
                        .font(LR.wide(9, .bold)).tracking(0.8).foregroundStyle(LR.dim).lineLimit(2)
                    details(info, font: .custom("AvenirNext-Medium", size: 14), ink: LR.row, noteInk: Color(hex: "#E8A0AE"))
                } else {
                    Text(hint).font(.custom("AvenirNext-Medium", size: 14)).foregroundStyle(LR.row)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 4) {
                Image(systemName: "circle").font(.system(size: 11, weight: .bold)).foregroundStyle(LR.row)
                Text(count == 1 ? "1 mark here" : "\(count) marks here").font(.custom("AvenirNext-Medium", size: 14))
                    .foregroundStyle(LR.row).lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                hintButton("Ask", glyph: "triangle", id: "map-ask", action: ask)
                hintButton("Open quest", glyph: "circle", id: "map-open-quest", action: open)
            }
            .padding(.horizontal, 12)
            .background(Color.black.overlay(alignment: .top) { Rectangle().fill(LR.silver.opacity(0.6)).frame(height: 1) })
        }
        .background(Color.black.opacity(0.55))
    }

    // MARK: Rebirth

    private var rebirthPanel: some View {
        VStack(alignment: .trailing, spacing: 10) {
            VStack(alignment: .leading, spacing: 8) {
                if let info {
                    HStack(spacing: 10) {
                        MapNumber(mark: info.mark, size: 13)
                            .frame(width: 26, height: 26).background(Circle().fill(Color(hex: "#585960")))
                        Text(info.mark.entry.title).font(RB.font(16, "Bold")).foregroundStyle(.white).lineLimit(2)
                        Spacer(minLength: 4)
                        Text(info.status).font(RB.font(11, "Bold")).foregroundStyle(.white)
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(Capsule().fill(info.mark.entry.state == .done ? MapInk.rbDone : RB.blue))
                    }
                    .padding(.horizontal, 10).padding(.vertical, 8)
                    .background(AngledTab().fill(RB.pill))
                    Text(info.kindLabel + " · " + info.mark.entry.whereText).font(RB.font(12)).foregroundStyle(RB.dim).lineLimit(2)
                    details(info, font: RB.font(14, "Medium"), ink: RB.ink, noteInk: Color(hex: "#86333B"))
                } else {
                    Text(hint).font(RB.font(14, "Medium")).foregroundStyle(RB.ink)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 8).fill(.white))
            .shadow(color: .black.opacity(0.12), radius: 3, y: 1)
            HStack(spacing: 8) {
                angledButton("Ask", glyph: "triangle", id: "map-ask", action: ask)
                angledButton("Open quest", glyph: "circle", id: "map-open-quest", action: open)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
    }

    private func angledButton(_ title: String, glyph: String, id: String, action: @escaping () -> Void) -> some View {
        Button { Feedback.tap(); action() } label: {
            HStack(spacing: 8) {
                Image(systemName: glyph).font(.system(size: 10, weight: .bold))
                    .frame(width: 20, height: 20).overlay(Circle().strokeBorder(.white, lineWidth: 1.2))
                Text(title).font(RB.font(15))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 20).frame(minHeight: 44)
            // Not yet usable: a lighter grey plate, the white words still well over 4.5:1 on it.
            .background(AngledTab().fill(Color(hex: info == nil ? "#5A5C61" : "#151515")))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .disabled(info == nil)
        .accessibilityIdentifier(id)
    }

    // MARK: Red Dead

    private var rdrPanel: some View {
        HStack(alignment: .bottom, spacing: 10) {
            VStack(alignment: .leading, spacing: 8) {
                if let info {
                    Text(info.mark.entry.title).font(RD.title(19)).foregroundStyle(RD.white).lineLimit(2)
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .frame(maxWidth: .infinity)
                        .overlay(Rectangle().strokeBorder(RD.rule, lineWidth: 1))
                        .overlay(Rectangle().strokeBorder(RD.rule.opacity(0.5), lineWidth: 1).padding(3))
                    Text((info.kindLabel + " · " + info.status).uppercased()).font(RD.cond(13)).tracking(1)
                        .foregroundStyle(RD.dim).frame(maxWidth: .infinity)
                    details(info, font: RD.cond(15, "Medium"), ink: RD.white, noteInk: Color(hex: "#E0605A"))
                    Text(info.mark.entry.whereText).font(RD.cond(12, "Medium")).foregroundStyle(RD.dim)
                        .frame(maxWidth: .infinity).lineLimit(1)
                } else {
                    Text(hint).font(RD.cond(15, "Medium")).foregroundStyle(RD.white)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(hex: "#1B1A19"))
            .overlay(Rectangle().strokeBorder(RD.rule, lineWidth: 1).padding(3))
            VStack(alignment: .trailing, spacing: 2) {
                hintButton(waypoint ? "Clear waypoint" : "Set waypoint", glyph: "xmark", id: "map-waypoint", action: setWaypoint)
                hintButton("Open mission", glyph: "circle", id: "map-open-quest", action: open)
                hintButton("Ask", glyph: "triangle", id: "map-ask", action: ask)
            }
            .fixedSize()
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
    }

    // MARK: Plain

    private var plainPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let info {
                Eyebrow(text: info.kindLabel + " · " + info.status)
                Text(info.mark.entry.title).font(style.title(22)).foregroundStyle(style.ink).lineLimit(2)
                Text(info.mark.entry.whereText.uppercased()).font(.system(size: 11, weight: .semibold)).tracking(1.1)
                    .foregroundStyle(style.dim).lineLimit(1)
                details(info, font: .callout, ink: style.ink, noteInk: style.accent2)
            } else {
                Eyebrow(text: "Map")
                Text(hint).foregroundStyle(style.ink)
            }
            HStack(spacing: 10) {
                // Before a mark is picked both are outlines with a faint edge, their words still easy to read.
                PackButton(title: "Ask", icon: "magnifyingglass", dimmed: info == nil, action: ask)
                    .disabled(info == nil).accessibilityIdentifier("map-ask")
                PackButton(title: "Open quest", icon: "doc.text", filled: true, dimmed: info == nil, action: open)
                    .disabled(info == nil).accessibilityIdentifier("map-open-quest")
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(style.panel)
        .overlay(alignment: .top) { Rectangle().fill(style.accent).frame(height: 2) }
    }

    // MARK: Shared parts

    /// The next thing to do (or what it waits on), and where exactly the mark is.
    private func details(_ info: MapInfo, font: Font, ink: Color, noteInk: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if let line = info.line {
                Text(line).font(font).foregroundStyle(info.mark.entry.state == .later ? noteInk : ink)
                    .lineLimit(3).fixedSize(horizontal: false, vertical: true)
            }
            if let note = info.note {
                Text(note).font(font).foregroundStyle(ink.opacity(0.85)).lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// A game-style button hint: the words and the pad button's mark, like "ASK △".
    private func hintButton(_ title: String, glyph: String, id: String, action: @escaping () -> Void) -> some View {
        let rdr = style.lookKind == .rdr2
        return Button { Feedback.tap(); action() } label: {
            HStack(spacing: 6) {
                if !rdr { glyphView(glyph) }
                Text(rdr ? title.uppercased() : title)
                    .font(rdr ? RD.title(15) : .custom("AvenirNext-Medium", size: 14))
                    .tracking(rdr ? 1 : 0)
                    .foregroundStyle(rdr ? RD.white : LR.row).lineLimit(1)
                if rdr { glyphView(glyph) }
            }
            .padding(.horizontal, 6).frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .disabled(info == nil)
        .opacity(info == nil ? 0.72 : 1)   // dimmed, but the words stay above 4.5:1 on the dark panel
        .accessibilityLabel(title)
        .accessibilityIdentifier(id)
    }

    private func glyphView(_ glyph: String) -> some View {
        Image(systemName: glyph).font(.system(size: 9, weight: .bold))
            .foregroundStyle(style.lookKind == .rdr2 ? RD.white : LR.row)
            .frame(width: 18, height: 18)
            .overlay(Circle().strokeBorder(style.lookKind == .rdr2 ? RD.white : LR.row, lineWidth: 1))
    }
}
