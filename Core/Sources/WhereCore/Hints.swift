import Foundation

/// A "don't miss" note: a hidden fight and how to unlock it, something that can be missed for good, a part of
/// the game that closes for a while, or something in an area worth coming back for. Written as a spoiler-safe clue.
public struct Hint: Codable, Hashable, Identifiable {
    public var id: String
    /// "hidden-fight", "missable", "locked-after" or "come-back".
    public var kind: String
    public var clue: String
    public var how: [String]?
    public var area: String?
    /// The quest it is about, if any.
    public var quest: String?
    /// The story step from which it may show (a first run keeps it hidden before then).
    public var from: String?
    /// The story step (or quest) whose start or finish closes it.
    public var until: String?
    public var chapter: Int?
    /// Lightning Returns: the last day it can be done.
    public var day: Int?
    /// The last chapter it can be done in.
    public var closesAfter: Int?
    /// When it closes, in words, where no step marks it.
    public var untilText: String?
    public var sources: Int?

    public init(id: String, kind: String, clue: String) {
        self.id = id
        self.kind = kind
        self.clue = clue
    }

    /// The kind in a few plain words, for its label.
    public var label: String {
        switch kind {
        case "hidden-fight": return "Hidden fight"
        case "missable": return "Can be missed"
        case "locked-after": return "Closes for a while"
        default: return "Come back later"
        }
    }

    /// Hints that can be lost come first, then hidden fights, then places to come back to.
    var rank: Int { ["missable": 0, "locked-after": 1, "hidden-fight": 2][kind] ?? 3 }
}

public enum HintState: Hashable {
    case now, gone, done
}

public extension Pack {
    func hint(_ id: String) -> Hint? { hints?.first { $0.id == id } }
    func hints(forQuest id: String) -> [Hint] { (hints ?? []).filter { $0.quest == id } }
}

public extension Engine {
    /// Whether this hint may show yet. A first run keeps it hidden until its step is open or reached, or its
    /// chapter comes, so a clue never points past where he is. Replays show everything.
    func shows(_ hint: Hint, _ progress: GameProgress) -> Bool {
        if progress.isReplay { return true }
        if let from = hint.from, !reached(from, progress) { return false }
        if let chapter = hint.chapter, let now = currentChapter(progress), chapter > now { return false }
        return true
    }

    /// Done once its quest is done; gone once the step that closes it has started, or its chapter or day has passed.
    func state(_ hint: Hint, _ progress: GameProgress) -> HintState {
        if let q = hint.quest, progress.done.contains(q) { return .done }
        if let until = hint.until, hint.kind == "missable",
           progress.done.contains(until) || progress.active.contains(until) { return .gone }
        if let last = hint.closesAfter, let now = currentChapter(progress), now > last { return .gone }
        if let day = hint.day, hint.kind == "missable", progress.day > day { return .gone }
        return .now
    }

    /// The hints to show for an area (nil for every area), soonest-to-lose first. Ones he can no longer act on
    /// stay out, unless `all` is set.
    func hints(_ progress: GameProgress, area: String? = nil, all: Bool = false) -> [Hint] {
        (pack.hints ?? [])
            .filter { area == nil || $0.area == nil || $0.area == area }
            .filter { shows($0, progress) && (all || state($0, progress) == .now) }
            .sorted { ($0.rank, $0.chapter ?? $0.day ?? 0, $0.clue) < ($1.rank, $1.chapter ?? $1.day ?? 0, $1.clue) }
    }

    /// The hints a first run keeps out of sight, by id (so Ask doesn't answer from them).
    func hiddenHints(_ progress: GameProgress) -> Set<String> {
        Set((pack.hints ?? []).filter { !shows($0, progress) }.map(\.id))
    }

    /// When a hint closes, in a few words, or nil.
    func closes(_ hint: Hint, _ progress: GameProgress) -> String? {
        if let last = hint.closesAfter { return "Do it by the end of " + pack.chapterName(last) }
        if let day = hint.day { return "Do it by Day \(day)" }
        if let text = hint.untilText { return text }
        if let until = hint.until, hint.kind == "missable" {
            return progress.isReplay || reached(until, progress) ? "Do it before " + pack.title(of: until)
                : "Do it before the story moves on"
        }
        return nil
    }

    private func reached(_ id: String, _ progress: GameProgress) -> Bool {
        if progress.done.contains(id) || progress.active.contains(id) { return true }
        if nextUp(progress).contains(where: { $0.id == id }) { return true }
        guard let s = pack.step(id) else { return pack.quest(id) != nil }
        let reached = pack.steps.filter { progress.done.contains($0.id) || progress.active.contains($0.id) }
            .map(\.order).max() ?? -1
        return reached >= s.order
    }
}
