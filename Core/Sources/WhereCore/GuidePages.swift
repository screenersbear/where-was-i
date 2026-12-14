import Foundation

/// An in-depth page of the guide: one boss fight, one character's build, or a piece of gear and how to
/// upgrade it. Laid out as titled sections of short lines, written in the guide's own words.
public struct GuidePage: Codable, Hashable, Identifiable {
    public var id: String
    /// "boss", "build" or "gear".
    public var kind: String
    public var title: String
    /// The character a build is for, or who fights a solo boss.
    public var who: String?
    public var area: String?
    /// The chapter it belongs to; a first run keeps it hidden until then.
    public var chapter: Int?
    /// The story step where the fight happens; a first run keeps it hidden until that step is open.
    public var step: String?
    /// The side quest it belongs to, for optional bosses.
    public var quest: String?
    /// "Level 30 or so", "From Chapter 7", "Endgame".
    public var level: String?
    public var weak: [String]?
    public var resist: [String]?
    public var sections: [GuideSection]
    public var keywords: [String]?
    /// 1 when only one guide gives the details.
    public var sources: Int?

    public init(id: String, kind: String, title: String, sections: [GuideSection]) {
        self.id = id
        self.kind = kind
        self.title = title
        self.sections = sections
    }
}

public struct GuideSection: Codable, Hashable {
    public var title: String
    public var lines: [String]

    public init(title: String, lines: [String]) {
        self.title = title
        self.lines = lines
    }
}

public extension Pack {
    func guide(_ id: String) -> GuidePage? { guides?.first { $0.id == id } }
    /// The boss page for a story step, if the fight has one.
    func bossGuide(forStep id: String) -> GuidePage? { guides?.first { $0.kind == "boss" && $0.step == id } }
    func bossGuide(forQuest id: String) -> GuidePage? { guides?.first { $0.kind == "boss" && $0.quest == id } }
    /// Other boss pages on the same story step, when one step holds back-to-back fights.
    func sameFight(as page: GuidePage) -> [GuidePage] {
        guard let step = page.step else { return [] }
        return (guides ?? []).filter { $0.kind == "boss" && $0.step == step && $0.id != page.id }
    }
}

public extension Engine {
    /// Whether a first run may show this page yet. A boss stays hidden until its step is open or done, or
    /// its chapter is reached, so its name spoils nothing. Replays show everything.
    func shows(_ page: GuidePage, _ progress: GameProgress) -> Bool {
        if progress.isReplay { return true }
        if let step = page.step {
            if progress.done.contains(step) || progress.active.contains(step) { return true }
            if nextUp(progress).contains(where: { $0.id == step }) { return true }
            guard let s = pack.step(step) else { return false }
            let ordered = pack.steps.sorted { $0.order < $1.order }
            let reached = ordered.last { progress.done.contains($0.id) || progress.active.contains($0.id) }
            return (reached?.order ?? -1) >= s.order
        }
        if let chapter = page.chapter { return chapter <= (currentChapter(progress) ?? 1) }
        return true
    }

    /// The pages (and don't-miss hints) a first run keeps out of sight, by id.
    func hiddenGuides(_ progress: GameProgress) -> Set<String> {
        Set((pack.guides ?? []).filter { !shows($0, progress) }.map(\.id)).union(hiddenHints(progress))
    }
}
