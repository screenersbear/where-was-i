import Foundation

/// The app's rules for "where am I and what's next". tools/spot_ref.py is the same logic in Python;
/// both run checks/spots-*.json so they can't drift apart.
public struct Engine {
    public let pack: Pack
    let stepsByID: [String: Step]
    private let questsByID: [String: Quest]
    private let chainIndex: [String: Int]

    public init(pack: Pack) {
        self.pack = pack
        stepsByID = Dictionary(pack.steps.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        questsByID = Dictionary(pack.quests.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var index: [String: Int] = [:]
        for (i, chain) in pack.chains.enumerated() { index[chain.id] = i }
        chainIndex = index
    }

    public func chainSteps(_ chainID: String) -> [Step] {
        pack.steps.filter { $0.chain == chainID }.sorted { $0.order < $1.order }
    }

    private func requirements(of id: String) -> [Requirement] {
        stepsByID[id]?.requires ?? questsByID[id]?.requires ?? []
    }

    // MARK: Find my spot

    /// Turns his answers into finished and current steps.
    public func findSpot(_ answers: SpotAnswers) -> (done: Set<String>, active: Set<String>) {
        var done = Set<String>()
        var active = Set<String>()

        func markDone(_ id: String) {
            guard !done.contains(id), stepsByID[id] != nil || questsByID[id] != nil else { return }
            done.insert(id)
            for req in requirements(of: id) { markDone(req.id) }
        }

        for chain in pack.chains {
            let answer = answers.chains[chain.id]
            let status = answer?.status ?? "notYet"
            let steps = chainSteps(chain.id)
            if status == "done" {
                steps.forEach { markDone($0.id) }
            } else if status == "started" && chain.ask == "pieces" {
                (answer?.pieces ?? []).forEach { markDone($0) }
            } else if status == "started", let first = steps.first {
                let pick = stepsByID[answer?.pick ?? first.id] ?? first
                for step in steps where step.order < pick.order { markDone(step.id) }
                for req in pick.requires { markDone(req.id) }
                active.insert(pick.id)
            }
        }
        (pack.startDone ?? []).forEach { markDone($0) }
        active.subtract(done)
        return (done, active)
    }

    // MARK: What's open

    private func met(_ req: Requirement, _ done: Set<String>, _ active: Set<String>) -> Bool {
        done.contains(req.id) || (req.state == "active" && active.contains(req.id))
    }

    /// Main-story steps he can do now, best first: the step he's on, then the rest of the chains he has started
    /// (after 1-3 comes 1-4, even when 1-4 only opens at night), then what's open at this hour, then the game's order.
    /// Chains he hasn't started come only once his started ones are done, and the home page offers them as choices.
    public func nextUp(_ progress: GameProgress) -> [Step] {
        let done = progress.done, active = progress.active
        let touched = Set((done.union(active)).compactMap { stepsByID[$0]?.chain })
        var ranked: [((Int, Int, Int, Int, Int), Step)] = []
        for step in pack.steps where !done.contains(step.id) {
            guard step.requires.allSatisfy({ met($0, done, active) }) else { continue }
            if let from = step.fromDay, progress.day < from { continue }
            let openNow = Engine.inWindow(progress.time, step.hours)
            let chain = step.chain.flatMap { chainIndex[$0] } ?? chainIndex.count
            let started = step.chain.map { touched.contains($0) } ?? true
            let key = (active.contains(step.id) ? 0 : 1, started ? 0 : 1, openNow ? 0 : 1, chain, step.order)
            ranked.append((key, step))
        }
        return ranked.sorted { $0.0 < $1.0 }.map { $0.1 }
    }

    /// Recap lines: the last finished step of each chain he has touched, current chains first.
    public func previouslyOn(_ progress: GameProgress, limit: Int = 3) -> [Step] {
        let current = Set(progress.active.compactMap { stepsByID[$0]?.chain })
        let touched = current.sorted { (chainIndex[$0] ?? 99) < (chainIndex[$1] ?? 99) }
        var others = pack.chains.map(\.id).filter { !current.contains($0) }
        if pack.has("linear") { others.reverse() }   // chapter games: the most recent chapters first
        var lines: [Step] = []
        for chainID in touched + others {
            let finished = chainSteps(chainID).filter { progress.done.contains($0.id) && $0.recap != nil }
            if let last = finished.last { lines.append(last) }
        }
        return Array(lines.prefix(limit))
    }

    /// Whether his stats cover a need, counting levels the story has already given him.
    public func statOK(_ need: Need, _ progress: GameProgress) -> Bool {
        guard let stat = pack.stats.first(where: { $0.id == need.stat }) else { return true }
        let options = stat.options ?? []
        let want = options.firstIndex(of: need.atLeast) ?? 0
        var have = progress.stats[need.stat].flatMap { options.firstIndex(of: $0) } ?? 0
        for (level, stepID) in stat.impliedBy ?? [:] where progress.done.contains(stepID) {
            if let i = options.firstIndex(of: level) { have = max(have, i) }
        }
        return have >= want
    }

    public enum LockReason: Hashable {
        case after(String)
        case fromDay(Int)
        case fromChapter(Int)
        case notOpenIn(Int)        // first run: its region can't be reached in this chapter
        case onlyIn(Int)           // tied to one chapter that has passed; Chapter Select brings it back
        case story(String)         // waits on a main story part he hasn't passed (chapter games)
        case laterPart(Int)        // its region opens at this part of the chapter he's in
        case shutAfter(Int)        // its region shut after this part, for the rest of the chapter
        case needs(stat: String, level: String)
    }

    public struct Locked: Identifiable {
        public var quest: Quest
        public var reason: LockReason
        public var id: String { quest.id }
    }

    public struct SideQuestList {
        public var ready: [Quest]
        public var later: [Locked]
    }

    /// Side quests in one area he hasn't finished: ones he can do now, and ones that open later.
    public func sideQuests(_ progress: GameProgress, area: String) -> SideQuestList {
        var list = SideQuestList(ready: [], later: [])
        let sorted = pack.quests.sorted { $0.title.lowercased() < $1.title.lowercased() }
        for quest in sorted where quest.isSideQuest && quest.area == area && !progress.done.contains(quest.id) {
            if let to = quest.days?.to, progress.day > to { continue }
            if let reason = lockReason(quest, progress) {
                list.later.append(Locked(quest: quest, reason: reason))
            } else {
                list.ready.append(quest)
            }
        }
        return list
    }

    public func lockReason(_ quest: Quest, _ progress: GameProgress) -> LockReason? {
        if let missing = quest.requires.first(where: { !met($0, progress) }) {
            if pack.chapters != nil, let step = stepsByID[missing.id], step.chapter != nil { return .story(missing.id) }
            return .after(missing.id)
        }
        if let from = quest.days?.from, progress.day < from { return .fromDay(from) }
        if let from = quest.fromChapter, let now = currentChapter(progress), now < from { return .fromChapter(from) }
        // First run, or a replay with a chapter loaded (after the credits everything is open).
        if let now = currentChapter(progress), !openIn(quest, chapter: now) {
            return quest.chapterOnly == true ? .onlyIn(quest.fromChapter ?? 1) : .notOpenIn(now)
        }
        if let now = currentChapter(progress) {
            switch partState(quest, chapter: now, step: storyStep(progress)) {
            case .before(let part, _)?: return .laterPart(part)
            case .shutRest(let part)?: return .shutAfter(part)
            default: break
            }
        }
        if let need = quest.needs.first(where: { !statOK($0, progress) }) {
            return .needs(stat: need.stat, level: need.atLeast)
        }
        return nil
    }

    public func describe(_ reason: LockReason) -> String {
        switch reason {
        case .after(let id): return "After \(pack.title(of: id))"
        case .fromDay(let day): return "From Day \(day)"
        case .fromChapter(let chapter): return "From " + pack.chapterName(chapter)
        case .notOpenIn(let chapter): return "Not reachable in " + pack.chapterName(chapter)
        case .onlyIn(let chapter): return "Only in " + pack.chapterName(chapter) + (pack.has("replay") ? ". Replay it with Chapter Select." : "")
        case .story(let id):
            guard let step = stepsByID[id], let chapter = step.chapter, let n = partNumber(step) else {
                return "After \(pack.title(of: id))"
            }
            return "After " + pack.chapterName(chapter) + ", part \(n.part)"
        case .laterPart(let part): return "Reachable from part \(part) of this \(pack.storyUnit)"
        case .shutAfter(let part): return "Not reachable after part \(part) of this \(pack.storyUnit)"
        case .needs(let stat, let level):
            let label = pack.stats.first { $0.id == stat }?.label ?? stat
            return "\(label): \(level)"
        }
    }

    // MARK: Chapters and replays

    /// The chapter he's in. First run: the chapter of the step he's on, else of the first story step not done.
    /// Replay: the chapter he loaded with Chapter Select, or nil after the credits (everything open).
    public func currentChapter(_ progress: GameProgress) -> Int? {
        guard pack.chapters != nil else { return nil }
        if progress.isReplay { return progress.replayChapter }
        let ordered = pack.steps.sorted { $0.order < $1.order }
        if let on = ordered.last(where: { progress.active.contains($0.id) })?.chapter { return on }
        return ordered.first { !progress.done.contains($0.id) }?.chapter ?? pack.chapters?.last?.number
    }

    /// How many of a quest or group he still has to do (0 when finished).
    public func remaining(_ quest: Quest, _ progress: GameProgress) -> Int {
        if progress.done.contains(quest.id) { return 0 }
        let total = quest.count ?? 1
        return max(0, total - (progress.counts?[quest.id] ?? 0))
    }

    /// Whether he can do it while in this chapter: its own chapter for chapter-only things,
    /// otherwise any chapter from its first that lets him roam its region.
    public func openIn(_ quest: Quest, chapter: Int) -> Bool {
        let from = quest.fromChapter ?? 1
        if quest.chapterOnly == true { return chapter == from }
        guard chapter >= from, let c = pack.chapter(chapter) else { return false }
        return c.openAreas.contains(quest.area)
    }

    /// Where to go with Chapter Select, in a few words.
    public func replayHint(_ quest: Quest) -> String {
        let from = quest.fromChapter ?? 1
        if quest.chapterOnly == true { return "Only in " + pack.chapterName(from) }
        let open = (pack.chapters ?? []).map(\.number).filter { openIn(quest, chapter: $0) }
        guard let first = open.first, let last = open.last else { return pack.chapterName(from) }
        if pack.story != nil { return first == last ? pack.chapterName(first) : "From \(pack.chapterName(first)) on" }
        return first == last ? "Chapter \(first)" : "Chapter \(first) on, or \(last) with every region open"
    }

    public struct Missed: Identifiable {
        public var quest: Quest
        public var left: Int
        public var openNow: Bool
        public var blocked: Bool          // waits on another quest first
        public var hint: String
        public var id: String { quest.id }
    }

    public struct MissedArea: Identifiable {
        public var area: Area
        public var items: [Missed]
        public var id: String { area.id }
    }

    static let kindOrder = ["side", "canvas", "quest-chain", "intel", "cards", "challenge", "minigame", "collectible"]

    /// Replay mode: everything he hasn't done, by region. What he can do in the chapter he loaded comes first,
    /// then things tied to one chapter, then by chapter, kind and name.
    public func missed(_ progress: GameProgress) -> [MissedArea] {
        pack.areas.compactMap { area in
            let items = pack.quests.filter { $0.area == area.id }.compactMap { q -> Missed? in
                let left = remaining(q, progress)
                guard left > 0 else { return nil }
                let open = reachableNow(q, progress)
                let blocked = !q.requires.allSatisfy { met($0, progress) }
                return Missed(quest: q, left: left, openNow: open, blocked: blocked, hint: replayHint(q))
            }
            .sorted { Engine.sortKey($0) < Engine.sortKey($1) }
            return items.isEmpty ? nil : MissedArea(area: area, items: items)
        }
    }

    static func sortKey(_ m: Missed) -> (Int, Int, Int, Int, Int, String) {
        (m.openNow ? 0 : 1, m.quest.chapterOnly == true ? 0 : 1, m.blocked ? 1 : 0, m.quest.fromChapter ?? 0,
         kindOrder.firstIndex(of: m.quest.kind) ?? kindOrder.count, m.quest.title.lowercased())
    }

    // MARK: Time

    public static func minutes(_ hhmm: String) -> Int {
        let parts = hhmm.split(separator: ":").compactMap { Int($0) }
        return parts.count == 2 ? parts[0] * 60 + parts[1] : 0
    }

    /// True when time is inside the window; windows can cross midnight. No time or no window means open.
    public static func inWindow(_ time: String?, _ hours: Hours?) -> Bool {
        guard let time, let hours else { return true }
        let t = minutes(time), a = minutes(hours.from), b = minutes(hours.to)
        return a <= b ? (a <= t && t < b) : (t >= a || t < b)
    }

    // MARK: Checks

    /// Every screen text that trips one of the pack's spoiler words: [(id, field, word)].
    public func spoilers() -> [(String, String, String)] {
        var hits: [(String, String, String)] = []
        func scan(_ id: String, _ field: String, _ texts: [String?]) {
            for case let text? in texts {
                for word in pack.spoilerWords where Engine.containsWord(text, word) {
                    hits.append((id, field, word))
                }
            }
        }
        for s in pack.steps {
            scan(s.id, "directions", s.directions); scan(s.id, "recap", [s.recap]); scan(s.id, "scene", [s.scene])
            scan(s.id, "place", [s.place]); scan(s.id, "meet", s.meet); scan(s.id, "boss", [s.boss])
        }
        for q in pack.quests {
            scan(q.id, "directions", q.directions); scan(q.id, "place", [q.place]); scan(q.id, "chainNote", [q.chainNote])
            scan(q.id, "requiresText", [q.requiresText]); scan(q.id, "reward", [q.reward])
            scan(q.id, "places", q.places ?? []); scan(q.id, "hard", [q.hard])
        }
        return hits
    }

    /// Whole-word match, case ignored (matches the Python check's \b...\b).
    public static func containsWord(_ text: String, _ word: String) -> Bool {
        let pattern = "\\b" + NSRegularExpression.escapedPattern(for: word) + "\\b"
        return text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }
}
