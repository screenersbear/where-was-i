import Foundation

/// When a quest can be done, measured against where he is in the story: open now, about to close,
/// paused while its region is shut, opening later, or gone. Works on a replay too, from the chapter he loaded.
public enum QuestTiming: Hashable {
    case openNow
    case closing(String)
    case pausing(String)
    case opensLater(String)
    case gone(String)

    /// The words to show, or nil when there's nothing to say (open now, nothing closing).
    public var text: String? {
        switch self {
        case .openNow: return nil
        case .closing(let t), .pausing(let t), .opensLater(let t), .gone(let t): return t
        }
    }

    public var isClosing: Bool { if case .closing = self { return true } else { return false } }
    public var isPausing: Bool { if case .pausing = self { return true } else { return false } }
    public var isLater: Bool { if case .opensLater = self { return true } else { return false } }
    public var isGone: Bool { if case .gone = self { return true } else { return false } }
}

public extension Engine {
    /// The last chapter a quest can be done in: its own `closesAfter`, its one chapter for chapter-only things,
    /// else the chapter its `until` names ("End of Chapter 6"), or the one before the epilogue. nil means no end.
    func lastChapter(_ q: Quest) -> Int? {
        if let c = q.closesAfter { return c }
        if q.chapterOnly == true { return q.fromChapter ?? 1 }
        guard let until = q.until else { return nil }
        if let r = until.range(of: "Chapter [0-9]+", options: .regularExpression) {
            return Int(until[r].dropFirst("Chapter ".count))
        }
        if until.range(of: "epilogue", options: .caseInsensitive) != nil,
           let first = (pack.chapters ?? []).first(where: { ($0.label ?? "").range(of: "Epilogue", options: .caseInsensitive) != nil }) {
            return first.number - 1
        }
        return nil
    }

    /// When he can do this quest, from the story so far. nil when it's done, or the game has neither chapters nor days.
    func timing(_ quest: Quest, _ progress: GameProgress) -> QuestTiming? {
        if progress.done.contains(quest.id) || remaining(quest, progress) == 0 { return nil }
        if let chapters = pack.chapters, !chapters.isEmpty { return chapterTiming(quest, progress) }
        if pack.clock != nil || quest.days != nil { return dayTiming(quest, progress) }
        return nil
    }

    private func chapterTiming(_ q: Quest, _ progress: GameProgress) -> QuestTiming? {
        let name = { (n: Int) in self.pack.chapterName(n) }
        let replays = pack.has("replay")
        // A replay after the credits: the world is open again, but what closed with a chapter needs Chapter Select.
        guard let now = currentChapter(progress) else {
            guard let last = lastChapter(q) else { return .openNow }
            return .gone("Gone after " + name(last) + (replays ? " · load it with Chapter Select" : ""))
        }
        let from = q.fromChapter ?? 1
        if from > now { return .opensLater("Opens in " + name(from)) }
        let last = lastChapter(q)
        if let last, now > last {
            let hint = !progress.isReplay && replays ? " · replay it with Chapter Select" : ""
            return .gone("Gone after " + name(last) + hint)
        }
        // Waits on a main story part he hasn't passed yet. Parts go by number, so nothing ahead is spoiled.
        if let gate = storyGate(q), !storyPassed(gate, progress), let at = gate.chapter {
            if at > now { return .opensLater("Opens in " + name(at)) }
            let part = partNumber(gate)?.part ?? 1
            return .opensLater(at == now ? "Opens after part \(part) of this \(pack.storyUnit)" : "Opens after \(name(at)), part \(part)")
        }
        let numbers = (pack.chapters ?? []).map(\.number).sorted()
        let later = numbers.filter { $0 > now }
        let back = later.first { openIn(q, chapter: $0) }
        guard openIn(q, chapter: now) else {
            if let last, now == last { return .closing("Last chance: gone after " + name(last)) }
            if let back { return .opensLater("Back in " + name(back)) }
            if replays { return .opensLater("Back after the credits") }
            if let lastOpen = numbers.filter({ $0 < now && openIn(q, chapter: $0) }).last {
                return .gone("Gone after " + name(lastOpen))
            }
            return nil   // the guide doesn't know when its region opens: say nothing rather than guess
        }
        switch partState(q, chapter: now, step: storyStep(progress)) {
        case nil:
            if let last, now == last { return .closing("Last chance: gone after " + name(last)) }
            guard let next = later.first, !openIn(q, chapter: next) else { return .openNow }
            if let back { return .pausing("Region closes after this \(pack.storyUnit) · back in " + name(back)) }
            if replays { return .pausing("Region closes after this \(pack.storyUnit) · back after the credits") }
            return .closing("Last chance: region closes after " + name(now))
        case .inside(let closes, let backAt)?:
            if let backAt { return .pausing("Region closes after part \(closes) · back at part \(backAt)") }
            if let last, now == last { return .closing("Last chance: gone after part \(closes) of this \(pack.storyUnit)") }
            if let back { return .pausing("Region closes after part \(closes) · back in " + name(back)) }
            if replays { return .pausing("Region closes after part \(closes) · back after the credits") }
            return .closing("Last chance: region closes after part \(closes)")
        case .before(let part, let again)?:
            return .opensLater((again ? "Back at part " : "Reachable from part ") + "\(part) of this \(pack.storyUnit)")
        case .shutRest(let closed)?:
            if let last, now == last { return .gone("Gone after part \(closed) of " + name(now)) }
            if let back { return .opensLater("Back in " + name(back)) }
            if replays { return .opensLater("Back after the credits") }
            return .gone("Gone after part \(closed) of " + name(now))
        }
    }

    private func dayTiming(_ q: Quest, _ progress: GameProgress) -> QuestTiming {
        let day = progress.day
        if let from = q.days?.from, from > day { return .opensLater("From Day \(from)") }
        if let to = q.days?.to {
            if day > to { return .gone("Ended after Day \(to)") }
            if day == to { return .closing("Last day: gone after Day \(to)") }
            if to == day + 1 { return .closing("Gone after Day \(to), tomorrow") }
        }
        return .openNow
    }

    /// How many quests (in one area, or everywhere) are open, closing soon and opening later.
    /// A first run doesn't count what belongs to chapters still ahead of him.
    func timingCounts(_ progress: GameProgress, area: String?) -> (open: Int, closing: Int, later: Int) {
        var open = 0, closing = 0, later = 0
        let now = currentChapter(progress)
        for q in pack.quests where area == nil || q.area == area {
            if !progress.isReplay, let now, (q.fromChapter ?? 1) > now { continue }
            guard let t = timing(q, progress) else { continue }
            switch t {
            case .openNow, .pausing: open += 1
            case .closing: closing += 1
            case .opensLater: later += 1
            case .gone: break
            }
        }
        return (open, closing, later)
    }
}
