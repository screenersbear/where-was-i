import Foundation

/// One region's map picture, or one part of it when a region comes in several pictures.
/// In pack.json: "maps": [{"id": "town-1", "area": "town", "title": "Ember Town", "file": "maps/town.png", "w": 1000, "h": 1000}]
public struct RegionMap: Codable, Hashable, Identifiable {
    public var id: String
    public var area: String
    public var title: String?
    /// The picture, inside the pack's folder.
    public var file: String
    /// The picture's size in pixels; read from the picture itself when left out.
    public var w: Double?
    public var h: Double?

    public init(id: String, area: String, title: String? = nil, file: String, w: Double? = nil, h: Double? = nil) {
        self.id = id
        self.area = area
        self.title = title
        self.file = file
        self.w = w
        self.h = h
    }
}

/// Where a quest or story step sits on a map: x and y run 0 to 1 across and down the picture.
/// "sure" is "place" for an exact spot, "area" when the guides only say roughly where.
public struct MapPin: Codable, Hashable {
    public var map: String
    public var id: String
    public var x: Double
    public var y: Double
    public var sure: String?
    public var note: String?

    public init(map: String, id: String, x: Double, y: Double, sure: String? = nil, note: String? = nil) {
        self.map = map
        self.id = id
        self.x = x
        self.y = y
        self.sure = sure
        self.note = note
    }

    /// Only roughly here: drawn as a faint ring, not a sharp mark.
    public var isArea: Bool { sure == "area" }
}

public extension Pack {
    var hasMaps: Bool { !(maps ?? []).isEmpty }

    func regionMap(_ id: String) -> RegionMap? { (maps ?? []).first { $0.id == id } }

    /// A region's map parts, in the pack's order.
    func regionMaps(in area: String) -> [RegionMap] { (maps ?? []).filter { $0.area == area } }

    /// Regions that have a map, in the pack's order.
    var mappedAreas: [Area] { areas.filter { !regionMaps(in: $0.id).isEmpty } }

    func mapPins(on mapID: String) -> [MapPin] { (pins ?? []).filter { $0.map == mapID } }

    /// The pin for a quest or step, on its own region's map when it has pins on several.
    func pin(for id: String) -> MapPin? {
        let all = (pins ?? []).filter { $0.id == id }
        let home = step(id)?.area ?? quest(id)?.area
        return all.first(where: { regionMap($0.map)?.area == home }) ?? all.first
    }

    /// The map a quest or step is pinned on.
    func mapFor(_ id: String) -> RegionMap? { pin(for: id).flatMap { regionMap($0.map) } }

    /// The number the log gives an entry: its part in its chapter (its place in the story when the game has no
    /// chapters), or among its region's quests of its kind.
    func logNumber(_ id: String) -> Int {
        if let step = step(id) {
            // A chapter's main story counts its own parts, as "Part 2 of 3" does.
            let line = steps.filter { $0.chapter == step.chapter }.sorted { $0.order < $1.order }
            return (line.firstIndex { $0.id == id } ?? 0) + 1
        }
        guard let q = quest(id) else { return 0 }
        // Counted among its region's quests on the same log tab, so two cards on one tab never share a number.
        let kinds = logLayout.tabs.first(where: { $0.show.contains(q.kind) })?.show ?? [q.kind]
        let same = quests.filter { $0.area == q.area && kinds.contains($0.kind) }
        return (same.firstIndex { $0.id == id } ?? 0) + 1
    }

    /// The number a map pin shows: a quest's log number when it's on the log's first quest tab, else 0, and the
    /// pin shows its kind's mark instead. Story steps and the other tabs count on their own, so their numbers
    /// would repeat the quests' on the same map.
    func mapNumber(_ id: String) -> Int {
        guard let q = quest(id) else { return 0 }
        let main = logLayout.tabs.first { !$0.show.contains("story") }
        guard main?.show.contains(q.kind) ?? true else { return 0 }
        return logNumber(id)
    }
}

/// One pin as the map draws it: where, and the entry's state in the log (done, started, open now, later).
public struct MapMark: Identifiable, Hashable {
    public var pin: MapPin
    public var entry: LogEntry
    /// The number on the pin, or 0 when the pin shows its kind's mark (see Pack.mapNumber).
    public var number: Int
    public var id: String { pin.id }
}

public extension Engine {
    /// The log's entry for a pinned quest or step, or nil when the log keeps it hidden from him
    /// (story further on, quests of chapters or regions he hasn't reached on a first run).
    func mapEntry(_ id: String, _ progress: GameProgress) -> LogEntry? {
        if let step = pack.step(id) {
            let state: LogState = progress.done.contains(id) ? .done
                : progress.active.contains(id) ? .started
                : nextUp(progress).contains(where: { $0.id == id }) ? .open : .later
            if state == .later && !progress.isReplay { return nil }
            return entry(step, progress, state: state)
        }
        guard let quest = pack.quest(id) else { return nil }
        if !progress.isReplay {
            if let now = currentChapter(progress), (quest.fromChapter ?? 1) > now { return nil }
            if let reached = reachedAreas(progress), !reached.contains(quest.area) { return nil }
        }
        let e = entry(quest, progress)
        if !progress.isReplay, e.state == .later, let to = quest.days?.to, progress.day > to { return nil }
        return e
    }

    /// The marks on one map he may see, in the log's order.
    func marks(on mapID: String, _ progress: GameProgress) -> [MapMark] {
        pack.mapPins(on: mapID).compactMap { pin in
            mapEntry(pin.id, progress).map { MapMark(pin: pin, entry: $0, number: pack.mapNumber(pin.id)) }
        }
    }

    /// Whether the map would show this quest or step to him now.
    func showsOnMap(_ id: String, _ progress: GameProgress) -> Bool {
        pack.pin(for: id) != nil && mapEntry(id, progress) != nil
    }
}
