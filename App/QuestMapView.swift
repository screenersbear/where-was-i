import SwiftUI

/// The quest map: a region's map with a mark for each quest and story step pinned on it, coloured by
/// where it stands in his log (done, started, open now, later). Tapping a mark picks it and shows its
/// panel under the map, with Ask and Open quest. Opened from the menu's Map item, or from a quest's
/// "Show on map", which opens the right region and picks that quest.
struct QuestMapView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.packStyle) private var style
    let loaded: LoadedPack
    let focus: String?
    @Binding var path: [Route]
    /// The quest menu's tab: Rebirth's tab strip here switches it and goes back to the log.
    @Binding var logTab: String

    @State private var area = ""
    @State private var mapID = ""
    @State private var selected: String?
    @State private var waypoint: String?
    /// Marks still piled up at the closest zoom, listed under the map to pick one.
    @State private var crowd: [String] = []
    @State private var firstMap = ""
    @State private var firstCenter: String?
    @State private var started = false

    private var pack: Pack { loaded.pack }

    var body: some View {
        let progress = model.progress(pack.id)
        let engine = Engine(pack: pack)
        let areas = regions(engine, progress)
        let parts = pack.regionMaps(in: area)
        let map = parts.first(where: { $0.id == mapID }) ?? parts.first
        let marks = map.map { engine.marks(on: $0.id, progress) } ?? []
        let picked = marks.first(where: { $0.id == selected })
        let regionMarks = parts.flatMap { engine.marks(on: $0.id, progress) }
        let crowdMarks = crowd.compactMap { id in marks.first { $0.id == id } }
        let clock: (day: Int, maxDays: Int)? = style.lookKind == .lr && pack.has("clock") && !progress.isEmpty
            ? (day: progress.day, maxDays: pack.clock?.maxDays ?? 13) : nil
        MapScreenLayout(floating: style.lookKind == .rebirth) {
            if style.lookKind == .rebirth {
                // The tab strip at the very top, then the way back; another tab goes back to the log on that tab.
                RebirthMapTop(slots: RebirthSlot.strip(pack: pack, progress: progress, engine: engine),
                              pickTab: { slot in
                                  guard slot.id != RebirthSlot.mapID else { return }
                                  logTab = slot.id
                                  path.removeAll()
                              },
                              back: { if !path.isEmpty { path.removeLast() } })
            }
        } header: {
            MapHeader(areas: areas, area: area, parts: parts, mapID: map?.id ?? "",
                      done: regionMarks.filter { $0.entry.state == .done }.count, total: regionMarks.count,
                      pickArea: { id in
                          Feedback.tap()
                          withAnimation(Motion.calm) { area = id; mapID = pack.regionMaps(in: id).first?.id ?? ""; selected = nil; crowd = [] }
                      },
                      pickPart: { id in
                          Feedback.tap()
                          withAnimation(Motion.calm) { mapID = id; selected = nil; crowd = [] }
                      },
                      clock: clock)
        } map: { covered in
            if let map {
                MapCanvas(image: loaded.image(map.file), map: map, marks: marks, selected: selected, waypoint: waypoint,
                          centerOn: map.id == firstMap ? firstCenter : nil, centerZoom: focus == nil ? 1 : 1.6,
                          covered: covered, floating: style.lookKind == .rebirth,
                          crowd: { ids in withAnimation(Motion.calm) { selected = nil; crowd = ids } }) { id in
                    Feedback.tap()
                    withAnimation(Motion.calm) { selected = id; crowd = [] }
                }
                .id(map.id)
                .frame(maxHeight: .infinity)
                .frame(minHeight: 220)
            } else {
                Text("There's no map for this part of the game yet.").foregroundStyle(style.dim)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        } bottom: {
            if crowdMarks.count > 1 {
                MapCrowdList(marks: crowdMarks,
                             pick: { id in withAnimation(Motion.calm) { crowd = []; selected = id } },
                             close: { withAnimation(Motion.calm) { crowd = [] } })
            } else {
                MapPanel(info: picked.map { MapInfo($0, pack: pack) }, count: marks.count, waypoint: picked != nil && waypoint == selected,
                         ask: { path.append(.ask) },
                         open: {
                             guard let id = picked?.id else { return }
                             path.append(pack.step(id) != nil ? .step(id) : .quest(id))
                         },
                         setWaypoint: {
                             guard let id = picked?.id else { return }
                             withAnimation(Motion.calm) { waypoint = waypoint == id ? nil : id }
                         })
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("quest-map")
        .toolbar(style.lookKind == .rebirth ? Visibility.hidden : Visibility.automatic, for: .navigationBar)
        .onAppear { start(engine, progress, areas) }
    }

    /// Regions with a map that he has reached (every region in a replay or a game without chapters).
    private func regions(_ engine: Engine, _ progress: GameProgress) -> [Area] {
        let reached = engine.reachedAreas(progress)
        return pack.mappedAreas.filter { (reached?.contains($0.id) ?? true) || $0.id == area }
    }

    /// Opens on the focused quest's map with it picked, or else on the region he's in, centred on what he's doing.
    private func start(_ engine: Engine, _ progress: GameProgress, _ areas: [Area]) {
        guard !started else { return }
        started = true
        if let focus, let map = pack.mapFor(focus) {
            area = map.area
            mapID = map.id
            firstMap = map.id
            if engine.mapEntry(focus, progress) != nil {
                selected = focus
                firstCenter = focus
            }
            return
        }
        let chapterArea = engine.currentChapter(progress).flatMap { pack.chapter($0)?.area }
        let here = [engine.nextUp(progress).first?.area, chapterArea].compactMap { $0 }
            .first { id in areas.contains { $0.id == id } }
        area = here ?? areas.first?.id ?? pack.mappedAreas.first?.id ?? ""
        let parts = pack.regionMaps(in: area)
        // The part that holds what he's on, else the first.
        var doing: (part: String, mark: String)?
        for m in parts where doing == nil {
            if let on = engine.marks(on: m.id, progress).first(where: { $0.entry.state == .started }) { doing = (m.id, on.id) }
        }
        mapID = doing?.part ?? parts.first?.id ?? ""
        firstMap = mapID
        firstCenter = doing?.mark
    }
}

/// The region's name (tap to change region), how much of it is done, and the map's parts when it has several.
struct MapHeader: View {
    @Environment(\.packStyle) private var style
    let areas: [Area]
    let area: String
    let parts: [RegionMap]
    let mapID: String
    let done: Int
    let total: Int
    let pickArea: (String) -> Void
    let pickPart: (String) -> Void
    /// Lightning Returns' day and the clock's days, for the small Day readout. nil leaves it out.
    var clock: (day: Int, maxDays: Int)? = nil

    var body: some View {
        let name = areas.first { $0.id == area }?.name ?? ""
        VStack(alignment: .leading, spacing: 6) {
            if style.lookKind == .lr {
                HStack(spacing: 6) {
                    Text("HELP").font(LR.wide(9, .heavy)).foregroundStyle(LR.dim)
                    Text("Tap a mark to see the quest.").font(.custom("AvenirNext-Medium", size: 13)).foregroundStyle(LR.row)
                }
            }
            HStack(spacing: 10) {
                if style.lookKind == .rebirth {
                    Image(systemName: "map").font(.system(size: 15, weight: .bold)).foregroundStyle(.white)
                        .frame(width: 34, height: 34).background(Circle().fill(Color.black))
                        .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
                }
                Menu {
                    ForEach(areas) { a in
                        Button(a.id == area ? "\(a.name) (here)" : a.name) { pickArea(a.id) }
                            .accessibilityIdentifier("map-region-\(a.id)")
                    }
                } label: {
                    HStack(spacing: 6) {
                        Text(style.lookKind == .rdr2 ? name.uppercased() : name).font(nameFont).foregroundStyle(nameInk)
                            .lineLimit(1).minimumScaleFactor(0.7)
                        if areas.count > 1 {
                            Image(systemName: "chevron.down").font(.system(size: 12, weight: .bold)).foregroundStyle(nameInk)
                        }
                    }
                    .frame(minHeight: 44).contentShape(Rectangle())
                }
                .disabled(areas.count < 2)
                .accessibilityLabel("Region: \(name)")
                .accessibilityIdentifier("map-region")
                Spacer(minLength: 0)
                if let clock { LRMapDay(day: clock.day, maxDays: clock.maxDays) }
            }
            Text(countLine).font(countFont).foregroundStyle(countInk)
            if parts.count > 1 {
                HStack(spacing: 6) {
                    ForEach(Array(parts.enumerated()), id: \.element.id) { i, part in
                        Button { pickPart(part.id) } label: {
                            LookTabFace(label: part.title ?? "Part \(i + 1)", on: part.id == mapID)
                        }
                        .buttonStyle(PressStyle())
                        .accessibilityIdentifier("map-part-\(part.id)")
                        .accessibilityAddTraits(part.id == mapID ? .isSelected : [])
                    }
                }
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(band)
    }

    private var countLine: String {
        guard total > 0 else { return "No marks on this map yet" }
        switch style.lookKind {
        case .lr: return "Map · \(done) of \(total) done"
        case .rdr2: return "\(done) of \(total) done".uppercased()
        default: return "Quests \(done) of \(total) done"
        }
    }

    private var nameFont: Font {
        switch style.lookKind {
        case .lr: return .custom("AvenirNext-MediumItalic", size: 28)
        case .rebirth: return RB.font(20, "Bold")
        case .rdr2: return RD.title(26)
        case .plain: return style.title(26)
        }
    }

    private var nameInk: Color {
        switch style.lookKind {
        case .lr: return .white
        case .rebirth: return .white
        case .rdr2: return RD.white
        case .plain: return style.ink
        }
    }

    private var countFont: Font {
        switch style.lookKind {
        case .lr: return .custom("AvenirNext-Medium", size: 13)
        case .rebirth: return RB.font(13)
        case .rdr2: return RD.cond(14)
        case .plain: return .footnote.weight(.semibold)
        }
    }

    private var countInk: Color {
        switch style.lookKind {
        case .lr: return LR.dim
        case .rebirth: return .white
        case .rdr2: return RD.dim
        case .plain: return style.dim
        }
    }

    @ViewBuilder
    private var band: some View {
        switch style.lookKind {
        case .rebirth:
            LinearGradient(colors: [Color(hex: "#1F5A8C"), Color(hex: "#0B3693"), Color(hex: "#0B3693").opacity(0.75)],
                           startPoint: .leading, endPoint: .trailing)
        case .lr: Color.clear
        case .rdr2: Color(hex: "#121214")
        case .plain: Color.clear
        }
    }
}

/// "Show on map" on a quest's or step's full page, when the map shows it to him.
struct ShowOnMapButton: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.openRoute) private var openRoute
    let loaded: LoadedPack
    let id: String

    var body: some View {
        if Engine(pack: loaded.pack).showsOnMap(id, model.progress(loaded.id)) {
            PackButton(title: "Show on map", icon: "map") { openRoute(.map(id)) }
                .accessibilityIdentifier("show-on-map")
        }
    }
}

/// Which quests and steps have a pin, for the menus' "Show on map" and "Map" buttons.
struct MapLinks {
    var hasMaps = false
    var pinned: Set<String> = []

    init() {}

    init(pack: Pack) {
        hasMaps = pack.hasMaps
        pinned = Set((pack.pins ?? []).map(\.id))
    }
}

extension EnvironmentValues {
    @Entry var mapLinks = MapLinks()
}
